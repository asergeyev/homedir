#!/usr/bin/env bash
# 11-work-tools.sh — Install the private Go tools ~/.zprofile-work lists in GO_WORK_TOOLS (README step 6, once the
# work group is restored; homedir-upgrade runs it again to keep them current). Their GOPRIVATE comes from
# ~/.zprofile-work and their SSH URLs from ~/.config/git/config-work, so git runs with your config and 1Password's SSH
# agent, which may ask to approve the key. Without GO_WORK_TOOLS there is nothing to do: 03's ~/.zprofile-work is a
# template that only mentions it in a comment.
set -euo pipefail

[ $# = 0 ] || { echo "Usage: $(basename "$0")" >&2; exit 2; }
if [ -f "$HOME/.zprofile-work" ]; then
  # shellcheck source=/dev/null
  . "$HOME/.zprofile-work"
fi
if [ -z "${GO_WORK_TOOLS:-}" ]; then
  echo "~/.zprofile-work sets no GO_WORK_TOOLS: restore the work group first (README step 6)."
  exit 0
fi

export PATH="$HOME/.local/share/mise/shims:$HOME/.local/bin:$HOME/go/bin:$PATH"
# Go tools land in ~/go/bin, as in 04-bootstrap-host.sh
export GOBIN="$HOME/go/bin"
command -v go >/dev/null 2>&1 || { echo "go not found: run ./install/04-bootstrap-host.sh first" >&2; exit 1; }

echo "==> Private Go tools over SSH with your git config: 1Password may ask to approve the key"
for tool in $GO_WORK_TOOLS; do
  go install "$tool"
done
