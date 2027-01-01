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
mkdir -p /var/lib/xora; page drive "Drive Lock"; shot 0-drive-open 820x520
echo '{"ok": true, "locked": true, "firstStart": false, "recovery": false}' > /var/lib/xora/drive.json; page drive "Drive Lock"; shot 0-drive 820x520
xdotool mousemove 320 306 click 1; sleep 2; shot 0-drive-key 820x520; xdotool mousemove 280 257 click 1; sleep 2; xdotool type 12345678; sleep 1; shot 0-drive-check 820x520
/usr/libexec/xora/migrate look /w/pc; page migration Migration; shot 3-report
/usr/libexec/xora/migrate need Discord on > /dev/null; /usr/libexec/xora/migrate need "QuickBooks Desktop" on > /dev/null; sleep 5; shot 3a-dont-switch
/usr/libexec/xora/migrate need "QuickBooks Desktop" off > /dev/null; python3 - <<'PY'
import glob, json
for f in glob.glob("/tmp/r/xora-migrate/report.json"):
    d = json.load(open(f)); d.update(away=0, held=0); json.dump(d, open(f, "w"))
PY
sleep 5; shot 3b-ready
xdotool mousemove 500 900 click --repeat 25 --delay 60 5; sleep 2; shot 4-report-down
gcc -O2 -o /tmp/speed build_files/speed/speed.c -lm -lpthread; XORA_SPEED_ENGINE=/tmp/speed XORA_SPEED_SECONDS=0.5 /usr/libexec/xora/speed run
python3 - <<'PY'
import json
p = "/root/.local/share/xora/speed/results.json"; d = json.load(open(p))
d.update(boot_seconds=12.0, launch={"Files": 0.62, "Text Edit": 1.24}, memory_gb=1.27); json.dump(d, open(p, "w"))
PY
page speed "Speed Test"; shot 5-speed
for p in windows:Windows nearby:Nearby backups:Backups; do page "${p%:*}" "${p#*:}"; done
# Software Update with pretend answers: nothing kept, this version kept, an older one kept.
sed -n '/^def status/,/^def /p' /usr/libexec/xora/update | head -40
cat > /usr/libexec/xora/update <<'PY'
#!/usr/bin/python3
import json, os
v = lambda n: {"version": n, "digest": "x" + n, "built": ""}
kept = {"none": None, "this": {**v("44.2"), "booted": True}, "older": {**v("44.1"), "booted": False}}[open("/tmp/kept").read().strip()]
print(json.dumps({"current": v("44.2"), "previous": v("44.1"), "waiting": None, "system": None, "apps": [], "running": False,
                  "auto": False, "error": "", "checked": 0, "goingBack": False, "kept": kept}))
PY
for k in none this older; do echo $k > /tmp/kept; page update "Software Update"; shot "6-update-$k" 820x760; done
pkill -x xora-hub; cat hub/errors.txt; ! grep -vE "propagateSizeHints|XDG|dbus|portal|^$" hub/errors.txt | grep -q "qrc:"
