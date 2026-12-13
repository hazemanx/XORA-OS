#!/bin/bash
# Mac-style navigation and a lighter background. Everything here is a
# default setting: no new programs, nothing extra running.

set -ouex pipefail
KW=kwriteconfig6

## Navigation, the way a Mac user expects it

# Window buttons on the left: close, minimize, zoom.
$KW --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
$KW --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ""

# Super+Tab switches apps (one entry per app, big icons), like Cmd+Tab.
$KW --file /etc/xdg/kwinrc --group TabBox --key LayoutName big_icons
$KW --file /etc/xdg/kwinrc --group TabBox --key ApplicationsMode 1

# Minimize pours the window into the dock (genie), instead of squashing.
$KW --file /etc/xdg/kwinrc --group Plugins --key magiclampEnabled true
$KW --file /etc/xdg/kwinrc --group Plugins --key squashEnabled false

# Search pops up in the middle of the screen, like Spotlight, on Super+Space.
$KW --file /etc/xdg/krunnerrc --group General --key FreeFloating true
$KW --file /etc/xdg/kglobalshortcutsrc --group services --group org.kde.krunner.desktop \
    --key _launch "Meta+Space	Alt+F2	Search"

# Notifications slide in at the top right.
$KW --file /etc/xdg/plasmanotifyrc --group Notifications --key PopupPosition TopRight

# Files: menus live in the top bar, not inside the window.
$KW --file /etc/xdg/dolphinrc --group MainWindow --key MenuBar Disabled

## Lighter background

# On-screen keyboard off by default (about 270 MB at idle). Touch builds,
# like the Framework 12, turn it back on in their hardware folder.
$KW --file /etc/xdg/kwinrc --group Wayland --key InputMethod ""
$KW --file /etc/xdg/kwinrc --group Wayland --key VirtualKeyboardEnabled false

# File search indexes names only, not file contents: far less disk and CPU work.
$KW --file /etc/xdg/baloofilerc --group General --key "only basic indexing" true

# KDE's update notifier: XORA's own Software Update replaces it.
rm -f /etc/xdg/autostart/org.kde.discover.notifier.desktop

# Screen-sharing helper for old X11 apps (about 125 MB). Modern apps share
# the screen without it.
rm -f /etc/xdg/autostart/org.kde.xwaylandvideobridge.desktop /etc/xdg/autostart/*xwaylandvideobridge*.desktop
