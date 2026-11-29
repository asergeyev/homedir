#!/usr/bin/env bash
# 08-vscode-extensions.sh — Link the VS Code `code` CLI (and Zed's `zed`, when 06 installed Zed) into ~/.local/bin
# and install the curated VS Code extensions.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"
CODE="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
# What Zed's own "Install CLI" links as zed
ZED="/Applications/Zed.app/Contents/MacOS/cli"

[ -x "$CODE" ] || { echo "VS Code not found in /Applications. Install it first (./install/05-install-apps.sh)." >&2; exit 1; }

echo "==> Linking ~/.local/bin/code..."
mkdir -p "$HOME/.local/bin"
ln -sfn "$CODE" "$HOME/.local/bin/code"
if [ -x "$ZED" ]; then
  echo "==> Linking ~/.local/bin/zed..."
  ln -sfn "$ZED" "$HOME/.local/bin/zed"
fi

echo "==> Installing curated extensions from conf/vscode/extensions.txt..."
while IFS= read -r ext; do
  [ -n "$ext" ] || continue
  case "$ext" in \#*) continue ;; esac
  "$CODE" --install-extension "$ext"
done <"$SRC/conf/vscode/extensions.txt"
