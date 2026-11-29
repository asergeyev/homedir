#!/usr/bin/env bash
# 06-install-optional-apps.sh [--all] — Ask about each optional GUI app and install the ones you pick: vendor
# downloads, Mac App Store apps (through mas; sign in to the App Store app first), and the download page for apps with
# no direct link. Apps already installed are skipped without asking; lines marked `off` are asked about only with
# --all. Safe to re-run.
set -euo pipefail
. "$(dirname "$0")/../lib/funcs.sh"
parse_flags "$@"
need_terminal

echo "==> Productivity"
want "Notion" "notes and docs" && try_install install_dmg_app "Notion" "https://www.notion.com/desktop/mac-apple-silicon/download"
want "Linear" "issue tracker" && try_install install_dmg_app "Linear" "https://desktop.linear.app/mac/dmg"
off mas_app 966085870 "TickTick" "tasks"

echo "==> Dev and networking"
want "Insomnia" "API client" && try_install install_dmg_app "Insomnia" "$(gh_asset_url 'Kong/insomnia' '^Insomnia\.Core-[0-9.]+\.dmg$')"
want "xbar" "menu bar plugins; 03 already linked the Git tags one" && try_install install_dmg_app "xbar" "$(gh_asset_url 'matryer/xbar' '^xbar\.v.*\.dmg$')"
want "Zed" "secondary editor" && try_install install_dmg_app "Zed" "$(gh_asset_url 'zed-industries/zed' '^Zed-aarch64\.dmg$')"
want "Wireshark" "packet inspection" && try_install install_dmg_app "Wireshark" "https://1.na.dl.wireshark.org/osx/Wireshark%20Latest%20Arm%2064.dmg"
want "Viscosity" "VPN" && try_install install_dmg_app "Viscosity" "https://www.sparklabs.com/downloads/Viscosity.dmg"
want "WhatCable" "USB-C cable checker" && try_install install_zip_app "WhatCable" "$(gh_asset_url 'darrylmorley/whatcable' '^WhatCable\.zip$')"
mas_app 1168254295 "AmorphousDiskMark" "disk benchmark"
off mas_app 1451685025 "WireGuard" "VPN"
off page "WiFiman" "UniFi Teleport VPN" "https://ui.com/download/app/wifiman-desktop" "WiFiman Desktop"

echo "==> Browsers and chat"
want "Google Chrome" "browser" && try_install install_dmg_app "Google Chrome" "https://dl.google.com/chrome/mac/universal/stable/GGRO/googlechrome.dmg"
want "Telegram" "messenger chat app" && try_install install_dmg_app "Telegram" "https://osx.telegram.org/updates/Telegram.dmg"
want "Discord" "chat" && try_install install_dmg_app "Discord" "https://discord.com/api/downloads/distributions/app/installers/latest?platform=osx&arch=arm64"
want "Zoom" "video calls" "zoom.us" && try_install install_pkg_app "zoom.us" "https://zoom.us/client/latest/Zoom.pkg?archType=arm64"
mas_app 310633997 "WhatsApp" "messenger chat app"

## requires email to download
page "Wispr Flow" "dictation" "https://wisprflow.ai"

echo "==> Hardware"
want "Logi Options+" "Logitech mouse settings; sign in to restore profile" "logioptionsplus" && try_install run_zip_installer "Logi Options+" "https://download01.logi.com/web/ftp/pub/techsupport/optionsplus/logioptionsplus_installer.zip"

## installers that are hard to automate
page "Display Pilot 2" "BenQ monitor settings" "https://www.benq.com/en-us/monitor/software/display-pilot-2.html"
page "Calibrite PROFILER" "monitor calibration" "https://calibrite.com/us/software-downloads/" "calibrite PROFILER"
off page "DisplayQuickit" "BenQ monitor firmware updates" "https://www.benq.com/en-us/monitor/software/display-quickit.html"

report_off
report_failed
