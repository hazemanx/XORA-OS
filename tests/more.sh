# Nearby, Get Apps, Windows Apps, Notification Center and Settings, tried in
# the signed-in session. Sourced by screenshots.yml after care.sh (uses its
# u, ok, hub, keys helpers and the same report).
more_tests() {
    echo "== Notification Center ==" >> "${R}"
    ok "the clock is XORA's" "org.xora.today" "$(vm 'grep -h plugin= ~/.config/plasma-org.kde.plasma.desktop-appletsrc | sort -u | tr "\n" " "')"
    vm "for i in 1 2 3; do gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications --method org.freedesktop.Notifications.Notify 'Mail' 0 'mail-message' \"Message \$i\" 'Lunch on Friday?' '[]' '{}' 2000; done" > /dev/null 2>&1
    sleep 8; mon "sendkey meta_l-n"; sleep 4; shot "61-notification-center"
    # The clock turns with the minute, not later.
    vm 'while [ "$(date +%S)" != 58 ]; do sleep 0.2; done'; mon "sendkey esc"; sleep 6; vm "date '+%l:%M %p'" > shots/clock.txt; shot "62-clock-after-the-minute"
    convert shots/62-clock-after-the-minute.png -crop 320x30+1120+0 +repage -scale 300% shots/62-clock-close.png 2> /dev/null

    echo "== Nearby ==" >> "${R}"
    # A second pretend person on this computer, with their own identity.
    vm "mkdir -p /tmp/ben/r /tmp/ben/in; printf '%s\n' '#!/bin/bash' 'exec env XDG_CONFIG_HOME=/tmp/ben/c XDG_RUNTIME_DIR=/tmp/ben/r XORA_NEARBY_INBOX=/tmp/ben/in XORA_NEARBY_PORT=53319 XORA_QUICKSHARE=/none ${H}/nearby \"\$@\"' > /tmp/ben/n; chmod +x /tmp/ben/n; /tmp/ben/n name \"Ben's phone\""
    vm "echo hello > \$HOME/Documents/notes.txt"
    # Nearby stops 25 s after nobody looks. Emulated ARM needs longer than that
    # for one step, so there both stay on until the last check.
    [[ "${A:-}" == aarch64 ]] && { u "${H}/nearby always on"; vm "/tmp/ben/n always on"; } >> shots/care-log.txt 2>&1
    vm "pkill -x xora-hub"; vm "systemd-run --user --quiet --collect ${H}/xora-hub nearby \$HOME/Send-docs/letter.docx"; sleep 4
    local i P J; for i in $(seq "${PATIENCE:-20}"); do vm "/tmp/ben/n status" > /dev/null; P="$(u "${H}/nearby status" 2> /dev/null | python3 -c "import json,sys;print(next((p['id'] for p in json.load(sys.stdin)['people'] if p['name']==\"Ben's phone\"),''))" 2> /dev/null)"; [[ -n "${P}" ]] && break; sleep 1; done
    ok "sees someone nearby" "ls:" "${P}"; sleep 3; shot "63-nearby"; behind quickshare
    ok "Quick Share is on too" '"quickshare": true' "$(u "${H}/nearby status" 2>&1)"
    u "${H}/nearby send ${P} docpdf \$HOME/Send-docs/letter.docx" > /dev/null 2>&1
    for i in $(seq "${PATIENCE:-30}"); do J="$(vm "/tmp/ben/n status" | python3 -c "import json,sys;print(next((j['id'] for j in json.load(sys.stdin)['jobs'] if j['state']=='asking'),''))" 2> /dev/null)"; [[ -n "${J}" ]] && break; sleep 1; done
    shot "64-nearby-waiting"; vm "/tmp/ben/n answer ${J} accept" > /dev/null; sleep 4; shot "65-nearby-sent"
    [[ "${A:-}" == aarch64 ]] && { for i in $(seq 40); do vm 'ls /tmp/ben/in/*.pdf' > /dev/null 2>&1 && break; sleep 3; done; echo "asked: ${J:-nobody}"; u "${H}/nearby status"; vm "/tmp/ben/n status"; } >> shots/care-log.txt 2>&1
    ok "a Word file arrives as a PDF" "PDF document" "$(vm 'file /tmp/ben/in/*')"
    # Ben sends something back while the window is closed: it opens and asks.
    vm "pkill -x xora-hub"; local M; M="$(vm "/tmp/ben/n status" | python3 -c "import json,sys;print(json.load(sys.stdin)['people'][0]['id'])" 2> /dev/null)"
    sleep 6; vm "echo from ben > /tmp/ben/photo.txt; /tmp/ben/n send ${M} original /tmp/ben/photo.txt" > /dev/null; sleep 7; shot "66-someone-sends"
    keys tab ret; behind accept; sleep 4; shot "67-accepted"
    [[ "${A:-}" == aarch64 ]] && { for i in $(seq 40); do vm 'test -s $HOME/Downloads/photo.txt' && break; sleep 3; done; echo "back to: ${M:-nobody}"; u "${H}/nearby status"; vm "/tmp/ben/n status"; } >> shots/care-log.txt 2>&1
    ok "accepting puts it in Downloads" "from ben" "$(vm 'cat $HOME/Downloads/photo.txt 2>&1')"
    [[ "${A:-}" == aarch64 ]] && u "${H}/nearby always off" >> shots/care-log.txt 2>&1
    vm "/tmp/ben/n stop; pkill -x xora-hub"; sleep 32
    ok "nothing runs once Nearby is closed" "none" "$(vm 'pgrep -f "[x]ora/nearby serve|[x]ora-quickshare" || echo none')"

    echo "== Settings and Get Apps ==" >> "${R}"
    vm "systemd-run --user --quiet systemsettings"; sleep 9; shot "68-settings"; vm "pkill systemsettings"
    u "${H}/get-apps status" > shots/get-apps.json 2>&1
    ok "the list is there" '"name": "GIMP"' "$(cat shots/get-apps.json)"
    hub apps 9; shot "69-get-apps"
    local app=handbrake ref=fr.handbrake.ghb; [[ "${A:-}" == aarch64 ]] && { app=gimp; ref=org.gimp.GIMP; }   # HandBrake isn't made for ARM
    ok "gets an app" '"ok": true' "$(u "${H}/get-apps get ${app}" 2>&1)"
    ok "it's installed" "${ref}" "$(vm 'flatpak list --app --columns=application')"
    ok "removes it" "was removed" "$(u "${H}/get-apps remove ${app}" 2>&1)"

    echo "== Migration ==" >> "${R}"
    # A folder copied from a Mac, chosen the way the page does it.
    vm "mkdir -p '/tmp/mac/Applications/Final Cut Pro.app/Contents' /tmp/mac/Applications/Figma.app/Contents /tmp/mac/Applications/Safari.app/Contents /tmp/mac/Users/ana/Music/Song.logicx /tmp/mac/Users/ana/Pictures; for i in 1 2 3; do echo x > /tmp/mac/Users/ana/Pictures/\$i.jpg; done"
    hub migration 6; shot "69b-migration"
    ok "looks at a Mac folder" '"ok": true' "$(u "${H}/migrate look /tmp/mac" 2>&1)"; sleep 6; shot "69c-migration-report"
    ok "saves the report in Documents" "Saved as XORA report.html" "$(u "${H}/migrate save" 2>&1)"
    ok "says what a file is without opening it" "can't tell what this is" "$(u "${H}/migrate identify \$HOME/Documents/notes.txt" 2>&1)"
    vm "pkill -x xora-hub"

    echo "== Windows Apps ==" >> "${R}"
    ok "nothing of it is here until added" '"installed": false' "$(u "${H}/windows-apps status" 2>&1)"
    vm "cd /tmp && curl -fsSLO https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.9.9/npp.8.9.9.Installer.x64.exe && mv npp*.exe \$HOME/Downloads/"
    ok "an .exe opens with it" "xora-windows-open.desktop" "$(vm 'xdg-mime query default "$(xdg-mime query filetype $HOME/Downloads/npp.8.9.9.Installer.x64.exe)"')"
    # As a person: double-click it in Files, then the button.
    point() { printf '%s\n' "$@" > /tmp/point.txt; python3 .github/scripts/vmctl.py /tmp/point.txt shots > /dev/null 2>&1 || true; }
    vm "pkill -x xora-hub; pkill konsole; systemd-run --user --quiet --collect dolphin --new-window --select \$HOME/Downloads/npp.8.9.9.Installer.x64.exe"; sleep 14; shot "70-windows-app-in-files"
    point "dclick 582 170"; sleep 5; shot "70-windows-app-asks"   # Files asks before starting any app
    point "click 720 491"; sleep 10; shot "70-windows-apps-offer"
    ok "double-clicking an .exe in Files offers Windows Apps" "windows" "$(vm 'pgrep -af "[x]ora-hub windows"')"
    vm "pkill dolphin"; sleep 2; point "click 619 260"; behind windows; sleep 15; shot "71-windows-apps-adding"
    ok "the button adds it" '"busy": true' "$(u "${H}/windows-apps status" 2> /dev/null)"
    for i in $(seq 90); do W="$(u "${H}/windows-apps status" 2> /dev/null)"; grep -q '"busy": true' <<< "${W}" || break; sleep 5; done
    sleep 25; shot "72-windows-installer"           # what was double-clicked opens by itself
    ok "what was double-clicked then opens" "npp" "$(vm 'pgrep -af "[n]pp.*exe" | grep -v dolphin | head -3')"
    vm "pkill -f [n]pp.8.9.9.Installer"; sleep 8
    grep -q '"installed": true' <<< "${W}" || u "${H}/windows-apps install" >> shots/care-log.txt 2>&1
    u "${H}/windows-apps open \$HOME/Downloads/npp.8.9.9.Installer.x64.exe /S" >> shots/care-log.txt 2>&1
    vm "systemd-run --user --quiet --collect ${H}/windows-apps run notepad 0 \$HOME/Documents/notes.txt"; sleep 30; shot "73-notepadpp"
    [[ "${A:-}" == aarch64 ]] && { for i in $(seq 60); do vm 'pgrep -f "[n]otepad\+\+.exe"' > /dev/null && break; sleep 3; done
        u "${H}/windows-apps status"; vm "journalctl --user -b --no-pager | grep -iE 'windows-apps|wine|hangover|notepad' | tail -60"; } >> shots/care-log.txt 2>&1
    ok "the installed app runs" "notepad++" "$(vm 'pgrep -af "[n]otepad\+\+.exe" | head -2')"
    vm "ps -eo rss,comm --sort=-rss | head -14; free -m" > shots/windows-memory.txt 2>&1
    vm "pkill -f '[n]otepad[+][+][.]exe'"; sleep 12; hub windows 6; shot "74-windows-apps"
    ok "nothing runs when no Windows app is open" "none" "$(vm 'pgrep -f "[w]ineserver|[u]mu-run" || echo none')"
    ok "removes cleanly" '"ok": true' "$(u "${H}/windows-apps removeall" 2>&1)"
    ok "leaves nothing behind" "none" "$(vm 'ls -d $HOME/.local/share/xora/windows $HOME/.local/share/applications/xora-win-* 2> /dev/null || echo none')"
    # Speed Test: the numbers, and click-to-window times from the window manager.
    vm "pkill -x xora-hub"; sleep 3; u "env XORA_SPEED_SECONDS=1 ${H}/speed run" >> shots/care-log.txt 2>&1
    S="$(u "${H}/speed status" 2> /dev/null)"; echo "${S}" > shots/speed.json
    ok "Speed Test scores this computer" '"name": "One core"' "${S}"
    ok "Speed Test times start-up" '"name": "Start-up"' "${S}"
    ok "Speed Test times opening Files" '"name": "Opening Files"' "${S}"
    ok "Speed Test leaves nothing running" "none" "$(vm 'pgrep -f "[x]ora/speed" || echo none')"
    hub speed 6; shot "75-speed-test"
    vm "pkill -x xora-hub"
    vm "journalctl --user -b --no-pager | grep -iE 'xora-hub|qrc:|org.xora|nearby' | tail -60" > shots/more-log.txt 2>&1
}
