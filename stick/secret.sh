#!/usr/bin/env bash
# Asks for one secret with hidden input and saves it for the setup, so it never
# goes into a chat, a command line or the shell history.
#   stick/secret.sh tailscale      ~/.config/t3os/secrets/tailscale (mode 600)
# Run it in a terminal. macOS opens one with zsh, so this needs its own bash.
set -euo pipefail
name=${1:?usage: secret.sh <wifi|tailscale|claude|...>}
[[ $name =~ ^[a-z0-9-]+$ ]] || { echo "secret: use a short name such as wifi" >&2; exit 2; }
dir=${T3OS_HOME:-$HOME/.config/t3os}/secrets
umask 077
mkdir -p "$dir"
IFS= read -rs -p "Paste the $name secret and press Return. It stays hidden: " value
echo
[[ -n $value ]] || { echo "Nothing saved." >&2; exit 1; }
printf %s "$value" >"$dir/$name"
echo "Saved. You can close this window."
