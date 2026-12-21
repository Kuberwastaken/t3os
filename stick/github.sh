#!/usr/bin/env bash
# Sets up GitHub on a t3os box from the setup machine: gh signed in with this
# machine's gh token, a GitHub SSH key that stays on the box, a git identity,
# and pushes over SSH. With SIGN=1, commits and tags are signed with that key,
# registered on GitHub as a signing key, so they show Verified.
# Needs gh on this machine. Without it, run `ssh -t <host> gh auth login`.
#   GIT_NAME=... GIT_EMAIL=... [SIGN=1] stick/github.sh <ssh-host>
# GIT_NAME and GIT_EMAIL default to this machine's git config.
# Safe to run again. Each step skips what already works.
set -euo pipefail
host=${1:?usage: github.sh <ssh-host>}
r() { ssh -o BatchMode=yes -o ConnectTimeout=10 "$host" "$@"; }
gh auth token --hostname github.com >/dev/null 2>&1 || {
  echo "github: gh is not signed in on this computer. Sign in on the PC itself:
  ssh -t $host gh auth login --hostname github.com --git-protocol ssh --web" >&2
  exit 1
}
name=$(r hostname)

# gh: the shared token, stored in a file so fresh SSH and agent sessions can
# use it. It never prints.
if ! r 'gh auth status --hostname github.com >/dev/null 2>&1'; then
  gh auth token --hostname github.com | r 'umask 077; gh auth login --hostname github.com \
    --git-protocol ssh --skip-ssh-key --insecure-storage --with-token &&
    chmod 700 ~/.config/gh && chmod 600 ~/.config/gh/hosts.yml ~/.config/gh/config.yml'
fi

# GitHub's host keys from its API, then a key for Git over SSH. The private
# key stays on the box; this machine registers the public key.
gh api meta --jq '.ssh_keys[] | "github.com " + .' |
  r 'mkdir -p ~/.ssh && chmod 700 ~/.ssh && touch ~/.ssh/known_hosts &&
     while read -r line; do grep -qxF "$line" ~/.ssh/known_hosts || echo "$line" >>~/.ssh/known_hosts; done'
if ! r 'ssh -o BatchMode=yes -o ConnectTimeout=10 -T git@github.com </dev/null 2>&1 | grep -q "successfully authenticated"'; then
  r 'test -e ~/.ssh/id_ed25519 || ssh-keygen -q -t ed25519 -N "" -C "$(whoami)@$(hostname) GitHub" -f ~/.ssh/id_ed25519'
  pub=$(mktemp)
  r 'cat ~/.ssh/id_ed25519.pub' >"$pub"
  gh ssh-key add "$pub" --title "$name GitHub $(date +%F)"
  rm -f "$pub"
fi

git_name=${GIT_NAME:-$(git config --global user.name || true)}
git_email=${GIT_EMAIL:-$(git config --global user.email || true)}
[[ -n $git_name && -n $git_email ]] || { echo "github: set GIT_NAME and GIT_EMAIL" >&2; exit 1; }
r "git config --global user.name $(printf %q "$git_name") && git config --global user.email $(printf %q "$git_email") &&
   git config --global url.git@github.com:.pushInsteadOf https://github.com/ && git config --global init.defaultBranch main"
if [[ ${SIGN:-} == 1 ]]; then
  r 'git config --global gpg.format ssh && git config --global user.signingkey ~/.ssh/id_ed25519.pub &&
     git config --global commit.gpgsign true && git config --global tag.gpgsign true &&
     echo "$(git config --global user.email) $(cat ~/.ssh/id_ed25519.pub)" >~/.ssh/allowed_signers &&
     git config --global gpg.ssh.allowedSignersFile ~/.ssh/allowed_signers'
  pub=$(mktemp)
  r 'cat ~/.ssh/id_ed25519.pub' >"$pub"
  # Needs the admin:ssh_signing_key scope: gh auth refresh -s admin:ssh_signing_key
  gh api user/ssh_signing_keys --jq '.[].key' |
    grep -qF "$(awk '{ print $2 }' "$pub")" || gh ssh-key add "$pub" --type signing --title "$name signing $(date +%F)"
  rm -f "$pub"
fi

echo "== $name: GitHub checks"
r 'echo "gh: $(gh api user --jq .login)"; ssh -T git@github.com </dev/null 2>&1 | grep -o "successfully authenticated"
   echo "signing: $(git config --global gpg.format) key, commits $(git config --global commit.gpgsign)"'
