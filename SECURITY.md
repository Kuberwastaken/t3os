# Security

Report a problem in private: [open a security report](https://github.com/pingdotgg/t3os/security/advisories/new).
Please do not open a public issue for it. Only the newest release gets fixes.

## What t3os promises

- SSH takes keys only. The console login is locked unless you set a password.
- The first entry in the boot menu does not erase a disk that has partitions or
  a file system.
- VNC listens on the box itself and on your tailnet, not on your network.
- A new connection from the internet reaches only SSH and Tailscale, until you open
  another port.
- The Wi-Fi password, the Tailscale key and the SSH host key stay on your
  computer, your USB drive and your box.

[docs/security.md](docs/security.md) has the details. A way around one of these is
a security problem. So is a t3os script that sends
your data somewhere, or that lets someone on your network into the box.

## What is on purpose

- Agents have `sudo` with no password, and nothing separates them from each
  other. The box is the sandbox. Use a spare PC, and only accounts you trust on it.
- Boxes that you build with one setup key share an SSH host key.
- The USB drive, the ISO and `stick/.cache` hold secrets. Keep them private.
- First boot runs the newest installers of other projects, from their own
  sites. Report a problem in one of them to that project.
