#!/bin/bash
# Standard shortcuts: the keys Mac and Windows users already have in their
# fingers. Super is the Mac's Command key and the Windows key. Every one can
# be changed, and new ones created (any key combination for an app, a command
# or a script), in Settings > Keyboard > Shortcuts, which Control Center
# opens directly. The full list is in docs/shortcuts.md.
#
# Written as system defaults (/etc/xdg/kglobalshortcutsrc); a user's own
# changes always win. Entries for system parts are "keys,default,name";
# several keys for one action are separated by a tab. Shift+number keys are
# listed both ways (Wayland reports Super+Shift+3 as Super+#).

set -ouex pipefail

KW="kwriteconfig6 --file /etc/xdg/kglobalshortcutsrc"
TAB=$'\t'

# Windows
$KW --group kwin --key "Window Close" \
    "Meta+Q${TAB}Alt+F4,Alt+F4,Close Window"                            # Mac Cmd+Q, Windows Alt+F4
$KW --group kwin --key "Window Minimize" \
    "Meta+M${TAB}Meta+H${TAB}Meta+PgDown,Meta+PgDown,Minimize Window"   # Mac Cmd+M / Cmd+H
$KW --group kwin --key "Window Fullscreen" \
    "Meta+Ctrl+F,none,Make Window Fullscreen"                           # Mac Ctrl+Cmd+F
$KW --group kwin --key "Window Maximize" \
    "Meta+PgUp${TAB}Meta+Ctrl+M,Meta+PgUp,Maximize Window"
# Super+Q was the activity switcher; XORA doesn't use activities.
$KW --group plasmashell --key "manage activities" \
    "none,Meta+Q,Show Activity Switcher"

# Lock: Super+L (Windows), Ctrl+Super+Q (Mac)
$KW --group ksmserver --key "Lock Session" \
    "Meta+L${TAB}Screensaver${TAB}Meta+Ctrl+Q,Meta+L${TAB}Screensaver,Lock Session"

# Screenshots: Super+Shift+3 whole screen, Super+Shift+4 area (Mac);
# Super+Shift+S area (Windows). Super+Shift+5 opens Capture (see
# /usr/share/applications/xora-capture-menu.desktop).
$KW --group services --group org.kde.spectacle.desktop --key FullScreenScreenShot \
    "Shift+Print${TAB}Meta+#${TAB}Meta+Shift+3"
$KW --group services --group org.kde.spectacle.desktop --key RectangularRegionScreenShot \
    "Meta+Shift+Print${TAB}Meta+\$${TAB}Meta+Shift+4${TAB}Meta+Shift+S"

# Apps
$KW --group services --group systemsettings.desktop --key _launch "Meta+I"          # Windows Win+I
$KW --group services --group org.kde.plasma.emojier.desktop --key _launch \
    "Meta+.${TAB}Meta+Ctrl+Space"                                                     # Windows Win+. / Mac Ctrl+Cmd+Space
$KW --group services --group org.kde.plasma-systemmonitor.desktop --key _launch \
    "Ctrl+Esc${TAB}Ctrl+Shift+Esc${TAB}Meta+Alt+Esc"                                  # Windows Ctrl+Shift+Esc, Mac Cmd+Opt+Esc

# The system parts (window manager, desktop, lock) only read a user's own
# shortcut file, not the system defaults above (only the app entries were
# honored in testing). New accounts start from /etc/skel, so the same file
# goes there; changes in Settings still win.
install -D -m 0644 /etc/xdg/kglobalshortcutsrc /etc/skel/.config/kglobalshortcutsrc
