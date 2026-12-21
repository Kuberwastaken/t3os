#!/usr/bin/python3
"""Correct a clock that is more than a minute wrong, then write the hardware clock.

t3os-firstboot runs this as root before the downloads. The time comes from the
Date header of an HTTPS reply. A wrong clock makes good certificates look
expired, so this skips only OpenSSL's date check. The CA chain and the host name
must still be valid, and the time must fall inside the certificate's own dates.
So the network cannot fake the time without the private key of a real
certificate for one of HOSTS.
"""
import http.client
import ssl
import subprocess
import sys
import time
from email.utils import parsedate_to_datetime

# The second one is for networks that block Tailscale. Not archive.ubuntu.com: some of
# its servers are a minute off.
HOSTS = ("pkgs.tailscale.com", "www.cloudflare.com")
MAX_ERROR = 60  # seconds
NO_CHECK_TIME = 0x200000  # X509_V_FLAG_NO_CHECK_TIME, which ssl does not name


def clock_error(host: str) -> float:
    """Seconds that the system clock is ahead of the host's clock."""
    context = ssl.create_default_context()
    context.verify_flags |= NO_CHECK_TIME
    connection = http.client.HTTPSConnection(host, timeout=10, context=context)
    connection.connect()
    cert = connection.sock.getpeercert()
    start = time.time()
    connection.request("HEAD", "/")
    date = connection.getresponse().headers["Date"]
    middle = (start + time.time()) / 2
    if not date:
        raise ValueError(f"{host} sent no Date header")
    actual = parsedate_to_datetime(date).timestamp() + 0.5
    if not ssl.cert_time_to_seconds(cert["notBefore"]) <= actual <= ssl.cert_time_to_seconds(cert["notAfter"]):
        raise ValueError(f"{host} sent a time outside its certificate's dates")
    return middle - actual


if __name__ == "__main__":
    for host in HOSTS:
        try:
            error = clock_error(host)
            break
        except (OSError, ValueError, http.client.HTTPException) as reason:
            print(f"t3os: no trusted time from {host}: {reason}")
    else:
        sys.exit(1)
    if abs(error) > MAX_ERROR:
        time.clock_settime(time.CLOCK_REALTIME, time.time() - error)
        print(f"t3os: clock was {error:+.0f} s wrong, corrected from https://{host}")
    subprocess.run(["hwclock", "--systohc", "--utc"], check=True)
