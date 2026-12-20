#!/bin/bash
# Plain words and fewer technical doors.
# Apps are named for what they do, terminal and admin entry points are hidden,
# and right-click menus are trimmed to what a person actually uses.

set -ouex pipefail
A=/usr/share/applications

# name FILE "Name" "Short description"
name() {
    local f="${A}/$1"
    [[ -f "${f}" ]] || { echo "skip $1"; return 0; }
    # Drop translated names so every language shows the XORA name for now.
    sed -i -E '/^(Name|GenericName)\[[^]]*\]=/d' "${f}"
    sed -i -E "0,/^Name=.*/s//Name=$2/" "${f}"
    if grep -q '^GenericName=' "${f}"; then
        sed -i -E "0,/^GenericName=.*/s//GenericName=$3/" "${f}"
    else
        sed -i "0,/^Name=.*/s//&\nGenericName=$3/" "${f}"
    fi
}
name org.kde.dolphin.desktop        "Files"        "Browse your files"
name firefox.desktop                "Browser"      "Browse the web"
name org.mozilla.firefox.desktop    "Browser"      "Browse the web"
name org.kde.kdeconnect.sms.desktop "Messages"     "Texts from your phone"
sed -i -E '0,/^Icon=.*/s//Icon=org.kde.kdeconnect.sms/' "${A}/org.kde.kdeconnect.sms.desktop" || true
name org.kde.kdeconnect.app.desktop "Phone"        "Your paired phone"
sed -i -E '0,/^Icon=.*/s//Icon=xora-phone/' "${A}/org.kde.kdeconnect.app.desktop" || true
name org.kde.discover.desktop       "App Store"    "Get apps and updates"
name systemsettings.desktop         "Settings"     "Change how XORA works"
name org.kde.elisa.desktop          "Music"        "Play your music"
name org.kde.gwenview.desktop       "Photos"       "View pictures"
name org.kde.okular.desktop         "Preview"      "Open PDFs and documents"
name org.kde.kwrite.desktop         "Text Edit"    "Write plain text"
name org.kde.skanpage.desktop       "Scanner"      "Scan documents and photos"
name org.kde.plasma-systemmonitor.desktop "Activity Monitor" "See what apps are using"

# Terminal: not part of the base (it showed up in favorites even when hidden).
# KDE's crash reporter (DrKonqi) pulls it in and runs a service after every
# crash; crashes are still recorded in the system log without it.
# A terminal becomes an add-on for people who want one. If something needs
# Konsole, it stays installed but hidden.
if ! rpm -e plasma-drkonqi konsole; then
    [[ -f "${A}/org.kde.konsole.desktop" ]] && echo "NoDisplay=true" >> "${A}/org.kde.konsole.desktop"
fi

# Tools a terminal-free OS doesn't put in front of people:
#   kio-admin  -> "Act as Administrator" in Files
#   filelight  -> "View Disk Usage Statistics" (Storage in Settings replaces it)
#   kfind      -> old-style file finder (search covers it)
# rpm -e refuses if something else needs the package, so nothing else gets pulled out.
for p in kio-admin filelight kfind; do rpm -e "${p}" || echo "kept ${p} (needed by something)"; done

# Files right-click menu: keep the everyday items only.
KW=kwriteconfig6
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowOpenTerminal false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowCopyLocation false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowAddToPlaces false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowOpenInSplitView false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowCopyMoveMenu false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowSortBy false
$KW --file /etc/xdg/dolphinrc --group ContextMenu --key ShowViewMode false
