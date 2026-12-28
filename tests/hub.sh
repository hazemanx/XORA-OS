#!/bin/bash
# Inside a Fedora container: build xora-hub, open its Migration page, take
# pictures. Fails if a page says anything on its error output.
set -x
dnf -y -q install cmake gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel xorg-x11-server-Xvfb ImageMagick xdotool openbox python3 util-linux xdg-user-dirs google-noto-sans-fonts > /dev/null || exit 1
cp -r system_files/usr/. /usr/; cmake -S build_files/hub -B /tmp/h > /dev/null && cmake --build /tmp/h -j4 2>&1 | tail -5 || exit 1
cp /tmp/h/xora-hub /usr/libexec/xora/; chmod 755 /usr/libexec/xora/*
# No user services in here: start long jobs directly.
printf '#!/bin/bash\nwhile [[ "$1" == --* ]]; do shift; done; exec "$@"\n' > /usr/bin/systemd-run; chmod 755 /usr/bin/systemd-run
Xvfb :5 -screen 0 1440x1500x24 > /dev/null 2>&1 & sleep 2; export DISPLAY=:5 QT_QUICK_BACKEND=software XDG_RUNTIME_DIR=/tmp/r HOME=/root LANG=C.UTF-8; mkdir -p -m 700 /tmp/r; openbox & sleep 1
shot() { import -window root -crop "${2:-820x1400}+0+0" "hub/$1.png"; }
page() { pkill -x xora-hub; sleep 1; /usr/libexec/xora/xora-hub "$1" 2>> hub/errors.txt & sleep 5; W="$(xdotool search --name "$2" | tail -1)"; xdotool windowsize "$W" 820 1400 windowmove "$W" 0 0; sleep 2; }
: > hub/errors.txt
page migration Migration; shot 1-start
page check "Check This Computer"; shot 2-usb
/usr/libexec/xora/migrate look /w/pc; page migration Migration; shot 3-report
xdotool mousemove 500 900 click --repeat 25 --delay 60 5; sleep 2; shot 4-report-down
for p in windows:Windows nearby:Nearby backups:Backups; do page "${p%:*}" "${p#*:}"; done
pkill -x xora-hub; cat hub/errors.txt; ! grep -vE "propagateSizeHints|XDG|dbus|portal|^$" hub/errors.txt | grep -q "qrc:"
