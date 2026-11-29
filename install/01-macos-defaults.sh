#!/usr/bin/env bash
# 01-macos-defaults.sh — macOS preferences: ⌘' for Writing Tools and the mouse pointer size (as on the old Mac), the
# Russian (PC) input source, all file extensions shown, no .DS_Store files on network shares, screenshots in
# ~/Pictures/Screenshots, ~/projects in the Finder sidebar. Turns on Touch ID for sudo and the firewall (saying why
# before sudo asks) and says whether FileVault is off. Safe to re-run.
set -euo pipefail
. "$(dirname "$0")/../lib/common.sh"

echo "==> Keyboard: ⌘' for Show Writing Tools (applies after logging out and back in)..."
defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "Show Writing Tools" "@'"

echo "==> Mouse: pointer size..."
# macOS can refuse writes to the Accessibility domain from a terminal without Full Disk Access
defaults write com.apple.universalaccess mouseDriverCursorSize -float 1.29 2>/dev/null ||
  echo "    could not set the pointer size: System Settings > Accessibility > Display > Pointer size"

echo "==> Input sources: Russian (PC) next to U.S...."
# The restore's input-source list (com.apple.HIToolbox) didn't show up in the menu after the last reinstall; the Text
# Input Sources API applies at once. swift comes with the Command Line Tools.
swift -suppress-warnings - com.apple.keylayout.RussianWin <<'EOF' || echo "    add it in System Settings > Keyboard"
import Carbon

// Enabling a source that's already on changes nothing
for id in CommandLine.arguments.dropFirst() {
  let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
  guard let src = (TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])?.first,
    TISEnableInputSource(src) == noErr
  else { print("    no input source \(id)"); exit(1) }
  print("    on: \(id)")
}
EOF

echo "==> Finder: show all file extensions, no .DS_Store files on network shares..."
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true

echo "==> Screenshots go to ~/Pictures/Screenshots..."
mkdir -p "$HOME/Pictures/Screenshots"
defaults write com.apple.screencapture location -string "$HOME/Pictures/Screenshots"

echo "==> Finder sidebar: ~/projects in Favorites..."
mkdir -p "$HOME/projects"
# LSSharedFileList is deprecated, but sfltool lost its add command and the list's file is privacy-protected, so this
# is what still works (checked on macOS 27.2); swift comes with the Command Line Tools.
swift -suppress-warnings - "$HOME/projects" <<'EOF' || echo "    could not add it: drag ~/projects into the sidebar"
import CoreServices
import Foundation

let target = URL(fileURLWithPath: CommandLine.arguments[1]).resolvingSymlinksInPath().path
guard let list = LSSharedFileListCreate(nil, kLSSharedFileListFavoriteItems.takeUnretainedValue(), nil)?
  .takeRetainedValue()
else { exit(1) }
var seed: UInt32 = 0
let items = (LSSharedFileListCopySnapshot(list, &seed)?.takeRetainedValue() as? [LSSharedFileListItem]) ?? []
for item in items {
  if let url = LSSharedFileListItemCopyResolvedURL(item, 0, nil)?.takeRetainedValue() as URL?,
    url.resolvingSymlinksInPath().path == target
  {
    print("    already there: \(target)")
    exit(0)
  }
}
// Insert after the current last item: passing the kLSSharedFileListItemLast placeholder segfaults swift
guard let last = items.last,
  LSSharedFileListInsertItemURL(list, last, nil, nil, URL(fileURLWithPath: target) as CFURL, nil, nil) != nil
else { exit(1) }
print("    added \(target)")
EOF

echo "==> Security: Touch ID for sudo, the firewall on, FileVault checked..."
# sudo_local is the file macOS updates leave alone; one that's already there without pam_tid is someone's own
if ! grep -qs '^auth.*pam_tid\.so' /etc/pam.d/sudo_local; then
  if [ -e /etc/pam.d/sudo_local ]; then
    echo "    /etc/pam.d/sudo_local has no pam_tid.so: add 'auth sufficient pam_tid.so' to it for Touch ID"
  else
    printf '%s\n' '# Touch ID for sudo (homedir install/01)' 'auth       sufficient     pam_tid.so' |
      as_root "turn on Touch ID for sudo (/etc/pam.d/sudo_local)" tee /etc/pam.d/sudo_local >/dev/null ||
      echo "    could not turn on Touch ID for sudo"
  fi
fi
FW=/usr/libexec/ApplicationFirewall/socketfilterfw
case "$("$FW" --getglobalstate 2>&1)" in
  *disabled*)
    as_root "turn the macOS firewall on" "$FW" --setglobalstate on >/dev/null ||
      echo "    could not turn the firewall on: System Settings > Network > Firewall"
    ;;
esac
echo "    $("$FW" --getglobalstate 2>&1)"
fv=$(fdesetup status 2>&1 || true)
echo "    ${fv%%$'\n'*}"
case "$fv" in
  *"FileVault is Off"*) echo "    Turn it on: System Settings > Privacy & Security > FileVault" ;;
esac

# Restart what reads these settings now; the keyboard ones wait for a logout
killall Finder SystemUIServer Dock 2>/dev/null || true
echo "Done. Log out and back in for the keyboard changes (once, after the restore, also applies what it imports)."
