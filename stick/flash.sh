#!/usr/bin/env bash
# Writes the t3os ISO to a USB disk and checks every byte. Erases the whole
# disk. It refuses any disk that is not external USB, and it asks before it
# erases. A USB backup disk is also an external USB disk, so read the question.
#   stick/flash.sh disk14     macOS (a whole disk from `diskutil list external`)
#   stick/flash.sh sdb        Linux (a whole disk from `lsblk`)
#   stick/flash.sh sdb 'SanDisk Ultra 28.6G'
#                             no question, but the disk must still be that one.
#                             For an agent, after the user said yes to that disk.
# Raw disk writes need root, and macOS only allows them from a terminal app,
# so run it in Terminal (or similar), not from an agent's background shell.
# It writes its result to stick/.cache/flash.status ("wrote and verified ..."
# or "failed: ..."), so an agent can wait on that file.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
isos=("$here"/.cache/t3os-*.iso) # build.sh keeps only the newest
iso=${ISO:-${isos[0]}}
status=$here/.cache/flash.status
disk=${1:?usage: flash.sh diskN (macOS) or sdX (Linux)}
mkdir -p "$here/.cache"
echo "started $disk $(date +%T)" >"$status"
trap 'echo "failed: line $LINENO, exit $?" >"$status"' ERR
fail() { echo "$*" >&2; echo "failed: $*" >"$status"; exit 1; }
[[ -s $iso ]] || fail "no ISO at $iso; run stick/build.sh first"
# Disk names move when a drive is plugged in again, so compare what the disk is.
expected=${2:-}
confirm() { # <model and size>
  local words answer
  read -r -a words <<<"$1"
  echo "Everything on $disk will be erased: ${words[*]}"
  if [[ -n $expected ]]; then
    [[ ${words[*]} == "$expected" ]] || fail "$disk is '${words[*]}', not '$expected'"
  elif [[ -t 0 ]]; then
    read -r -p "Type erase to continue: " answer
    [[ $answer == erase ]] || fail "stopped, nothing was written"
  else
    fail "not confirmed. Ask the user, then run: flash.sh $disk '${words[*]}'"
  fi
}

if [[ $(uname -s) == Darwin ]]; then
  [[ $disk =~ ^disk[0-9]+$ ]] || fail "give a whole disk like disk14"
  info=$(diskutil info "$disk")
  grep -Eq 'Device Location: +External' <<<"$info" || fail "$disk is not external"
  grep -Eq 'Protocol: +USB' <<<"$info" || fail "$disk is not USB"
  diskutil list "$disk"
  confirm "$(sed -nE 's/^ *(Device \/ Media Name|Disk Size): *([^(]*).*/\2/p' <<<"$info" | tr '\n' ' ')"
  sudo -v
  size=$(stat -f %z "$iso")
  diskutil unmountDisk "/dev/$disk"
  # One sudo for write and check: a slow stick outlasts sudo's 5-minute cache.
  sudo sh -c 'dd if="$1" of="/dev/r$2" bs=4m status=progress && sync && cmp -n "$3" "$1" "/dev/$2"' sh "$iso" "$disk" "$size"
  diskutil eject "/dev/$disk"
else
  [[ $disk =~ ^[a-z]+$ && -b /dev/$disk ]] || fail "give a whole disk like sdb"
  dev=/dev/$disk
  info=$(lsblk -dno TRAN,TYPE,SERIAL "$dev")
  read -r tran kind _ <<<"$info"
  [[ $tran == usb && $kind == disk ]] || fail "$dev is not a USB disk"
  lsblk -o NAME,SIZE,LABEL,MOUNTPOINTS "$dev"
  confirm "$(lsblk -dno MODEL,SIZE "$dev")"
  # sudo-rs, the sudo of Ubuntu 26.04, wants a terminal for -v even without a password.
  sudo -n true 2>/dev/null || sudo -v
  size=$(stat -c %s "$iso")

  # Inspect the entire tree before unmounting anything. Refuse swap,
  # multiple mounts, and holders such as active LVM or encrypted volumes.
  mounts=()
  tree=$(lsblk -lnpo NAME,TYPE,MOUNTPOINTS "$dev")
  [[ -n $tree ]] || fail "cannot inspect $dev"
  while read -r part type mount; do
    [[ $type == disk || $type == part ]] || fail "$dev is in use ($part)"
    case "$mount" in
      "") ;;
      /media/*|/run/media/*|/mnt/*|/mnt) mounts+=("$part") ;;
      /*) fail "refusing to erase $dev with $part mounted at $mount" ;;
      *) fail "$part is in use ($mount)" ;;
    esac
  done <<<"$tree"
  for part in "${mounts[@]}"; do
    sudo umount "$part" || fail "cannot unmount $part"
  done
  # Check again after sudo and unmounts, including whole-disk filesystems.
  check=$(lsblk -lnpo NAME,TYPE,MOUNTPOINTS "$dev")
  [[ -n $check ]] || fail "cannot verify $dev"
  while read -r part type mount; do
    [[ ( $type == disk || $type == part ) && -z $mount ]] || fail "$dev is still in use"
  done <<<"$check"
  current=$(lsblk -dno TRAN,TYPE,SERIAL "$dev")
  [[ $current == "$info" ]] || fail "$dev changed while preparing to write"
  # Hold the disk exclusively while writing. This also catches mounts in
  # other namespaces and keeps verification in the same sudo session.
  sudo python3 -I - "$iso" "$dev" "$size" <<'PYTHON'
import os, subprocess, sys
iso, dev, size = sys.argv[1:]
fd = os.open(dev, os.O_WRONLY | os.O_EXCL)
subprocess.run(["dd", f"if={iso}", "bs=4M", "status=progress", "oflag=direct", "conv=fsync"],
               stdout=fd, check=True)
subprocess.run(["cmp", "-n", size, iso, dev], check=True)
PYTHON
  sudo eject "/dev/$disk" 2>/dev/null || true
fi
echo "wrote and verified $iso on $disk" | tee "$status"
