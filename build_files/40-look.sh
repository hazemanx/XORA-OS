#!/bin/bash
# XORA look: Manrope font, black and purple colors, dark theme,
# XORA wallpaper, top bar and dock (org.xora.desktop look package).

set -ouex pipefail

# Manrope (SIL Open Font License) from Google Fonts.
mkdir -p /usr/share/fonts/manrope
curl -fsSL --retry 8 --retry-all-errors -o "/usr/share/fonts/manrope/Manrope[wght].ttf" \
    "https://github.com/google/fonts/raw/main/ofl/manrope/Manrope%5Bwght%5D.ttf"
curl -fsSL --retry 8 --retry-all-errors -o /usr/share/fonts/manrope/OFL.txt \
    "https://github.com/google/fonts/raw/main/ofl/manrope/OFL.txt"
fc-cache -f /usr/share/fonts/manrope

# XORA color scheme: Breeze Dark with near-black backgrounds and purple accents.
SRC=/usr/share/color-schemes/BreezeDark.colors
DST=/usr/share/color-schemes/XORA.colors
sed -e 's/61,174,233/139,92,246/g' \
    -e 's/29,153,243/167,139,250/g' \
    -e 's/155,89,182/196,181,253/g' \
    -e 's/32,35,38/16,14,22/g' \
    -e 's/20,22,24/10,9,14/g' \
    -e 's/41,44,48/26,23,34/g' \
    -e 's/42,46,50/22,20,30/g' \
    -e 's/49,54,59/30,27,40/g' \
    -e 's/^Name=.*/Name=XORA/' \
    "${SRC}" > "${DST}"

# System-wide defaults for new users.
KW=kwriteconfig6
mkdir -p /etc/xdg
$KW --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage org.xora.desktop
$KW --file /etc/xdg/kdeglobals --group KDE --key widgetStyle Breeze
$KW --file /etc/xdg/kdeglobals --group General --key ColorScheme XORA
$KW --file /etc/xdg/kdeglobals --group General --key font "Manrope,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
$KW --file /etc/xdg/kdeglobals --group General --key menuFont "Manrope,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
$KW --file /etc/xdg/kdeglobals --group General --key toolBarFont "Manrope,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
$KW --file /etc/xdg/kdeglobals --group General --key smallestReadableFont "Manrope,8,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
$KW --file /etc/xdg/kdeglobals --group WM --key activeFont "Manrope,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1"
$KW --file /etc/xdg/kdeglobals --group Icons --key Theme XORA
gtk-update-icon-cache -f /usr/share/icons/XORA || true
$KW --file /etc/xdg/plasmarc --group Theme --key name breeze-dark

# Apps read colors straight from kdeglobals, so copy the scheme's color groups in.
python3 - "${DST}" /etc/xdg/kdeglobals <<'PY'
import configparser, sys
src = configparser.RawConfigParser(strict=False, interpolation=None)
src.optionxform = str
src.read(sys.argv[1])
dst = configparser.RawConfigParser(strict=False, interpolation=None)
dst.optionxform = str
dst.read(sys.argv[2])
for sec in src.sections():
    if sec.startswith("Colors:") or sec == "WM":
        if not dst.has_section(sec):
            dst.add_section(sec)
        for k, v in src.items(sec):
            dst.set(sec, k, v)
with open(sys.argv[2], "w") as f:
    dst.write(f, space_around_delimiters=False)
PY

# KDE's Welcome Center (KDE mascot, "running KDE Plasma") does not open at sign-in.
# It is started from more than one place, so remove the app itself.
rpm -e --nodeps plasma-welcome || true
rm -f /etc/xdg/autostart/org.kde.plasma-welcome.desktop /etc/xdg/autostart/*plasma-welcome*.desktop
$KW --file /etc/xdg/plasma-welcomerc --group General --key ShouldShow false

# Sign-in screen (Plasma Login Manager) uses the XORA wallpaper.
$KW --file /etc/plasmalogin.conf --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file:///usr/share/wallpapers/XORA/contents/images/3840x2400.png"

# Lock screen uses the XORA wallpaper too.
$KW --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file:///usr/share/wallpapers/XORA/"

# Motion: a little quicker than KDE's default, closer to a Mac.
$KW --file /etc/xdg/kdeglobals --group KDE --key AnimationDurationFactor 0.7

# Window effects built into this image (see build_files/kwin-effects/).
# Glass replaces the standard blur when it is present.
if [[ -s /usr/share/xora/kwin-effects.txt ]]; then
    while read -r id; do
        [[ -n "${id}" ]] && $KW --file /etc/xdg/kwinrc --group Plugins --key "${id}Enabled" true
        if [[ "${id}" == *glass* ]]; then
            $KW --file /etc/xdg/kwinrc --group Plugins --key blurEnabled false
        fi
    done < /usr/share/xora/kwin-effects.txt
fi
# Wobbly windows stay off: they blur windows on scaled screens.
$KW --file /etc/xdg/kwinrc --group Plugins --key wobblywindowsEnabled false
