#!/bin/bash
# Snap Layouts, like Windows 11: drag a window to the top of the screen and a
# small picker of layouts appears; drop the window on a spot to snap it there.
# Built on KZones (github.com/gerritdevriese/kzones, GPL-3.0), a KWin script:
# plain QML/JavaScript, nothing compiled, and it does nothing until a window
# is being moved. Pinned to a known commit; its license ships alongside it.
# Changes for XORA (GPL: noted here and in the files): shortcuts that clash
# with XORA's own are left unassigned (Super+Space is search, Super+arrows
# snap to halves and quarters like Windows).

set -ouex pipefail

KZONES=e261b5ffb7af5d16a42764349783b464c70719af
DEST=/usr/share/kwin/scripts/kzones
tmp="$(mktemp -d)"
curl -fsSL "https://github.com/gerritdevriese/kzones/archive/${KZONES}.tar.gz" | tar -xz -C "${tmp}"
mkdir -p "${DEST}"
cp -a "${tmp}/kzones-${KZONES}/src/." "${DEST}/"
cp "${tmp}/kzones-${KZONES}/LICENSE.md" "${DEST}/LICENSE.md"
rm -rf "${tmp}"

SC="${DEST}/contents/ui/components/Shortcuts.qml"
for seq in 'Meta+Up' 'Meta+Down' 'Meta+Left' 'Meta+Right' 'Meta+Space' 'Meta+Shift+Space' 'Meta+Backspace'; do
    sed -i "s|sequence: \"${seq}\"|sequence: \"\" // XORA: was ${seq}|" "${SC}"
done
sed -i 's|sequence: "Meta+Num+" + modelData|sequence: "" // XORA: was Meta+Num+N|' "${SC}"
if grep -n 'sequence: "Meta' "${SC}"; then echo "KZones still has a Super shortcut"; exit 1; fi

KW="kwriteconfig6 --file /etc/xdg/kwinrc"
$KW --group Plugins --key kzonesEnabled true
$KW --group Plugins --key xora-snapEnabled true   # Super+Z picker (our own script)
S="--group Script-kzones"
$KW $S --key enableZoneSelector true
$KW $S --key enableZoneOverlay true
# The full-screen zone map only when asked (Ctrl+Alt+C while dragging);
# the small picker at the top is the everyday way, like Windows.
$KW $S --key zoneOverlayShowWhen 1
$KW $S --key enableEdgeSnapping false
$KW $S --key fadeWindowsWhileMoving false
$KW $S --key showOsdMessages true
# Layouts like Windows 11's, with a small gap between windows.
$KW $S --key layoutsJson '[
 {"name":"Halves","padding":8,"zones":[{"x":0,"y":0,"width":50,"height":100},{"x":50,"y":0,"width":50,"height":100}]},
 {"name":"Two Thirds and One Third","padding":8,"zones":[{"x":0,"y":0,"width":66.67,"height":100},{"x":66.67,"y":0,"width":33.33,"height":100}]},
 {"name":"Thirds","padding":8,"zones":[{"x":0,"y":0,"width":33.33,"height":100},{"x":33.33,"y":0,"width":33.34,"height":100},{"x":66.67,"y":0,"width":33.33,"height":100}]},
 {"name":"Main and Two","padding":8,"zones":[{"x":0,"y":0,"width":50,"height":100},{"x":50,"y":0,"width":50,"height":50},{"x":50,"y":50,"width":50,"height":50}]},
 {"name":"Quarters","padding":8,"zones":[{"x":0,"y":0,"width":50,"height":50},{"x":50,"y":0,"width":50,"height":50},{"x":0,"y":50,"width":50,"height":50},{"x":50,"y":50,"width":50,"height":50}]},
 {"name":"Wide Center","padding":8,"zones":[{"x":0,"y":0,"width":25,"height":100},{"x":25,"y":0,"width":50,"height":100},{"x":75,"y":0,"width":25,"height":100}]}
]'
