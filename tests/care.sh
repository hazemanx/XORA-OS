# Software Update, Backups and Phone, tried the way a person would.
# Sourced by screenshots.yml (uses its vm, mon and shot helpers).
# Runs commands in the signed-in session, so permission questions behave
# as they do for a person at the screen.
R=shots/care.txt; : > "${R}"
u() { vm "systemd-run --user --quiet --wait --pipe --collect $*"; }
ok() { # what expected-text actual-text
    if grep -qF -- "$2" <<< "$3"; then echo "PASS  $1" >> "${R}"
    else echo "FAIL  $1 (wanted: $2; got: $(head -c 400 <<< "$3"))" >> "${R}"; BUDGET_FAILED=1; fi
}
# What a button does, for computers too slow to click on (arm-care.sh replaces it).
behind() { :; }
keys() { local k; for k in "$@"; do mon "sendkey ${k}"; sleep 0.4; done; }
hub() { vm "pkill -x xora-hub"; sleep 1; vm "systemd-run --user --quiet --collect /usr/libexec/xora/xora-hub $1"; sleep "${2:-6}"; }
H=/usr/libexec/xora

care_tests() {
    echo "== Nothing installs by itself ==" >> "${R}"
    ok "every compiled piece is in the system" "all there" "$(vm 'm=; for f in /usr/bin/ancs-client /usr/bin/uxplay /usr/lib/xora/bin/imsg /usr/lib/xora/scrcpy/scrcpy /usr/libexec/xora/xora-hub /usr/libexec/xora/xora-quicklook /usr/libexec/xora/xora-quickshare /usr/lib/xora/speed /usr/bin/restic; do [ -x $f ] || m="$m $f"; done; if [ -z "$m" ] && ancs-client --version > /dev/null 2>&1; then echo all there; else echo "missing:$m"; fi')"
    for t in rpm-ostreed-automatic.timer flatpak-system-update.timer bootc-fetch-apply-updates.timer; do
        ok "${t} is off" "masked" "$(vm "systemctl is-enabled ${t} 2>&1")"
    done
    ok "automatic updates start off" "disabled" "$(vm "systemctl is-enabled xora-update-auto.timer 2>&1")"
    ok "the daily look is on" "enabled" "$(vm "systemctl --user is-enabled xora-update-check.timer 2>&1")"

    echo "== Software Update ==" >> "${R}"
    vm "systemctl --user list-timers --all --no-pager; systemctl list-timers --all --no-pager" > shots/timers.txt 2>&1
    u "${H}/update check" > shots/update-check.json 2>&1
    ok "finds its own version" '"current": {"version": "4' "$(cat shots/update-check.json)"
    hub update 20; shot "30-software-update"
    # Automatic updates: cancel at the password, then give it.
    [[ -n "${NEW_DIGEST:-}" ]] && ok "this is the system that was just built" "${NEW_DIGEST}" "$(vm "rpm-ostree status --json")"
    local more=; grep -q '"system": null' shots/update-check.json || more=tab    # an update is waiting: one button more
    keys tab tab ${more} spc; sleep 4; shot "31-automatic-asks-password"
    keys esc; sleep 3
    ok "cancelled password changes nothing" "disabled" "$(vm "systemctl is-enabled xora-update-auto.timer 2>&1")"
    keys spc; sleep 4; keys x o r a ret; behind auto-on; sleep 5; shot "32-automatic-on"
    ok "password turns automatic on" "enabled" "$(vm "systemctl is-enabled xora-update-auto.timer 2>&1")"
    keys spc; behind auto-off; sleep 5
    ok "turning it off is one click" "disabled" "$(vm "systemctl is-enabled xora-update-auto.timer 2>&1")"

    echo "== Backups ==" >> "${R}"
    hub backups; shot "33-backups-no-drive"
    truncate -s 3G /tmp/usb.img; mkfs.exfat -L "My Passport" /tmp/usb.img > /dev/null
    mon "drive_add 0 if=none,id=usbd,file=/tmp/usb.img,format=raw"
    mon "device_add usb-storage,id=usbs,drive=usbd,removable=on"
    vm 'mkdir -p "$HOME/Documents/School [2026]"; echo "first draft" > "$HOME/Documents/School [2026]/essay.txt"; head -c 5000000 /dev/urandom > $HOME/Pictures/big.jpg'
    sleep 12; shot "34-backups-drive-found"
    ok "sees the drive" '"name": "My Passport"' "$(u "${H}/backup drives" 2>&1)"
    # The desktop's own Disks panel pops up and takes the keyboard; close it.
    keys esc; hub backups; keys tab ret; sleep 5; shot "35a-start-or-lock"
    keys tab ret; behind choose; sleep 5; shot "35-backups-ready"    # Start
    ok "uses the chosen drive" '"name": "My Passport", "present": true' "$(u "${H}/backup status" 2>&1)"
    keys tab ret; behind first-backup; sleep 25; shot "36-backed-up"
    ok "first backup finished" '"last": 17' "$(u "${H}/backup status" 2>&1)"
    vm 'echo "ruined it" > "$HOME/Documents/School [2026]/essay.txt"; rm $HOME/Pictures/big.jpg'
    ok "second backup" '"ok": true' "$(u "${H}/backup now" 2>&1)"
    D="$(u "${H}/backup dates" 2> /dev/null)"
    N="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1])["dates"]; print(len(d), d[-1]["id"], d[-1]["home"])' "${D}")"
    read -r COUNT OLD HOMEDIR <<< "${N}"
    # Two from here, plus one XORA makes by itself once a drive is chosen.
    ok "keeps every date" "yes" "$([[ "${COUNT:-0}" -ge 2 ]] && echo yes || echo "${COUNT}")"
    ok "old backup still lists the deleted photo" "big.jpg" "$(u "${H}/backup list ${OLD} ${HOMEDIR}/Pictures" 2>&1)"
    ok "brings back a deleted photo" '"ok": true' "$(u "${H}/backup restore ${OLD} ${HOMEDIR}/Pictures/big.jpg" 2>&1)"
    # Names with spaces and brackets, straight through.
    vm "printf '%s\n' '#!/bin/bash' 'exec ${H}/backup restore ${OLD} \"${HOMEDIR}/Documents/School [2026]/essay.txt\"' > /tmp/r.sh; chmod +x /tmp/r.sh"
    ok "brings back an old version" '"ok": true' "$(u /tmp/r.sh 2>&1)"
    ok "the old version is right" "first draft" "$(vm 'find $HOME/Restored -name essay.txt -exec cat {} \;')"
    ok "the photo is whole" "5000000" "$(vm 'find $HOME/Restored -name big.jpg -printf %s')"
    ok "today's file wasn't touched" "ruined it" "$(vm 'cat "$HOME/Documents/School [2026]/essay.txt"')"
    # Bring Back Files: from the button.
    hub backups; keys tab tab ret; sleep 8; shot "37-bring-back-files"
    ok "nothing stays running after a backup" "0" "$(vm 'pgrep -c restic')"
    archive_tests
    lock_tests
    after_lock_tests
    vm "udisksctl unmount --no-user-interaction -b \$(findmnt -rno SOURCE -T '/run/media/xora/My Passport') 2>&1; sync" >> shots/care-log.txt 2>&1
    mon "device_del usbs"; sleep 6; shot "38-drive-unplugged"
    ok "says the drive is gone" '"present": false' "$(u "${H}/backup status" 2>&1)"
    ok "asks for the drive" "Plug in My Passport" "$(u "${H}/backup now" 2>&1)"

    hub phone; shot "39-phone"
    vm "pkill -x xora-hub"
    vm "journalctl --user -b --no-pager | grep -iE 'xora-hub|qrc:' | tail -30" > shots/hub-log.txt 2>&1
}

# Big things move to the drive and come back; phone files never touch this
# computer. The iPhone is a folder standing in for one.
tree() { vm "cd \"\$HOME/Videos/Road Trip\" 2>/dev/null && { find . | sort; find . -type f -exec sha256sum {} + | sort; readlink link; } | sha256sum"; }
archive_tests() {
    local out
    echo "== Phone files straight to the drive ==" >> "${R}"
    vm 'mkdir -p /tmp/iph/DCIM/100APPLE; echo a > /tmp/iph/DCIM/100APPLE/IMG_0001.HEIC; echo b > /tmp/iph/DCIM/100APPLE/IMG_0002.MOV'
    ok "tools are in" '"tools":true' "$(u "${H}/iphone-cable status" 2>&1)"
    ok "no phone, no surprise" '"connected":false' "$(u "${H}/iphone-cable status" 2>&1)"
    local ip="env XORA_IPHONE_TEST_SOURCE=/tmp/iph ${H}/iphone-cable now"
    ok "copies new photos" '"copied":2' "$(u "${ip}" 2>&1)"
    ok "copies only new ones" '"copied":0' "$(u "${ip}" 2>&1)"
    vm 'rm /tmp/iph/DCIM/100APPLE/IMG_0001.HEIC; echo c > /tmp/iph/DCIM/100APPLE/IMG_0003.HEIC'
    ok "then the next one" '"copied":1' "$(u "${ip}" 2>&1)"
    ok "nothing kept on this computer" "none" "$(vm 'find $HOME -name "IMG_000*" | grep . || echo none')"
    ok "Android goes there too" "Test Phone: 3 new" "$(u "env XORA_SYNC_TEST_SOURCE=/tmp/fake-phone ${H}/phone-sync now" 2>&1)"

    echo "== Free up space on the phone ==" >> "${R}"
    local fp="env XORA_SYNC_TEST_SOURCE=/tmp/fake-phone ${H}/phone-sync"
    vm 'cd /tmp/fake-phone/Internal/DCIM/Camera && head -c 3000000 /dev/urandom > OLD_1.mp4 && head -c 2000000 /dev/urandom > OLD_2.jpg && echo keep > notes-old.txt && touch -d "60 days ago" OLD_1.mp4 OLD_2.jpg notes-old.txt; sha256sum OLD_1.mp4 | cut -c1-20 > /tmp/old.sum'
    ok "says how much" '"count": 2, "size": 5000000' "$(u "${fp} space 30" 2>&1)"
    ok "moves only old photos" "2 photos and videos are now only on your drive" "$(u "${fp} freespace 30" 2>&1)"
    ok "new photos and other files stay" "IMG_1.jpg IMG_2.jpg notes-old.txt" "$(vm 'ls /tmp/fake-phone/Internal/DCIM/Camera | tr "\n" " "')"
    out="$(u "${H}/backup dates" 2> /dev/null | python3 -c 'import json,sys;d=[x for x in json.load(sys.stdin)["dates"] if x["kind"]=="phone" and "Test Phone" in x["name"]];print(d[0]["id"], d[0]["home"])')"
    u "${H}/backup dates" >> shots/care-log.txt 2>&1
    ok "they're on the drive" "OLD_1.mp4" "$(u "${H}/backup list ${out}/Camera" 2>&1)"

    echo "== Archive ==" >> "${R}"
    vm 'mkdir -p "$HOME/Videos/Road Trip/empty" && cd "$HOME/Videos/Road Trip" && head -c 900000000 /dev/urandom > "clip 1.mov" && head -c 100000000 /dev/urandom > clip2.mov && ln -s "clip 1.mov" link'
    local before free1 free2; before="$(tree)"
    free1="$(vm 'sync; df --output=avail -B1M $HOME | tail -1')"
    hub backups; shot "56-free-up-space"
    keys tab tab tab tab tab tab ret; sleep 12; shot "57-big-files"
    keys tab ret; sleep 1; shot "58-are-you-sure"; keys ret; behind archive; sleep 4; shot "59-archiving"
    local i; for i in $(seq 1 40); do grep -q '"job": ""' <<< "$(u "${H}/backup status" 2> /dev/null)" && break; sleep 5; done
    sleep 4; shot "60-archived"
    ok "moved off this computer" "gone" "$(vm 'test -e "$HOME/Videos/Road Trip" || echo gone')"
    ok "it's on the drive" '"name": "Road Trip"' "$(u "${H}/backup archives" 2>&1)"
    free2="$(vm 'sync; sleep 35; df --output=avail -B1M $HOME | tail -1')"
    echo "INFO  room on this computer: ${free1} MB before, ${free2} MB after" >> "${R}"
    ok "the space really is free" "yes" "$( ((free2 - free1 > 800)) && echo yes || echo no)"
    TREE="${before}"
}
after_lock_tests() {
    echo "== After locking, a month of thinning out, and a clean-up ==" >> "${R}"
    ok "back up and clean up" '"ok": true' "$(u "${H}/backup now" 2>&1)"
    local id out
    id="$(u "${H}/backup archives" 2> /dev/null | python3 -c 'import json,sys;print(json.load(sys.stdin)["items"][0]["id"])')"
    ok "the archive is still there and comes back" '"ok": true' "$(u "${H}/backup bringback ${id}" 2>&1)"
    ok "every file is identical" "${TREE:-missing}" "$(tree)"
    out="$(u "${H}/backup dates" 2> /dev/null | python3 -c 'import json,sys;d=[x for x in json.load(sys.stdin)["dates"] if x["kind"]=="phone" and "iPhone" in x["name"]];print(d[-1]["id"], d[-1]["home"])')"
    ok "a photo deleted from the phone is still on the drive" "IMG_0001.HEIC" "$(u "${H}/backup list ${out}/100APPLE" 2>&1)"
    ok "delete an archive" '"ok": true' "$(u "${H}/backup drop ${id}" 2>&1)"
    vm 'rm -r "$HOME/Videos/Road Trip"'
    local peak; peak="$(u "${H}/backup status" 2> /dev/null | sed -nE 's/.*"peak": ([0-9]+).*/\1/p')"
    echo "INFO  most memory a backup used: ${peak} MB (ceiling 250)" >> "${R}"
    ok "backups stay light on memory" "yes" "$( ((${peak:-999} > 0 && ${peak:-999} <= 250)) && echo yes || echo no)"
    ok "no index kept on this computer" "none" "$(vm 'test -e $HOME/.cache/restic && du -sh $HOME/.cache/restic || echo none')"
}

# Locking: through the screens for the lock itself, then from the outside to
# make sure it really is locked, and from a "new computer" with only paper.
words() { local i c; for ((i = 0; i < ${#1}; i++)); do c="${1:i:1}"; keys "${c,,}"; done; }
as() { vm "cat > /tmp/in; printf '%s\n' '#!/bin/bash' 'exec ${H}/backup $2 < /tmp/in' > /tmp/s.sh; chmod +x /tmp/s.sh; systemd-run --user --quiet --wait --pipe --collect /tmp/s.sh" <<< "$1" 2> /dev/null; }
lock_tests() {
    echo "== Locked backups ==" >> "${R}"
    local name repo key
    name="$(vm "python3 -c 'import json,os;print(json.load(open(os.path.expanduser(\"~/.config/xora/backup.json\")))[\"folder\"])'")"
    repo="/run/media/xora/My Passport/XORA Backup/${name}"
    raw() { vm "systemd-run --user --quiet --wait --pipe --collect restic $1 --no-cache --no-lock --repo '${repo}' cat config" 2>&1; }
    ok "open before" '"version"' "$(raw --insecure-no-password)"
    hub backups; shot "46-not-locked"
    # Back Up Now, Bring Back, Phone Files, Change Drive, the checkbox, Show
    # Big Files, then Bring Back and Delete for the one archive, then Lock
    keys tab tab tab tab tab tab tab tab tab ret; sleep 2; shot "47-lock-disclaimer"
    keys tab spc; sleep 1; shot "48-lock-understood"; keys tab ret; sleep 1
    words testlock1; keys tab; words testlock1; sleep 1; shot "49-lock-password"; keys ret; sleep 4; shot "50-recovery-key"
    keys tab ret; behind save-key; sleep 6   # Save a File to Print
    key="$(vm "grep -oE '([0-9A-Z]{4}-){5}[0-9A-Z]{4}' '/var/home/xora/Documents/XORA Recovery Key.txt'")"
    ok "recovery key saved to print" "-" "${key}"
    vm "pkill -x dolphin"; sleep 3; mon "sendkey esc"; sleep 1
    shot "50b-after-save"
    keys tab ret; sleep 2                    # I Wrote It Down
    words "$(tail -c 10 <<< "${key}" | tr -d '-')"; sleep 1; shot "51-check-key"; keys ret; behind lock "${key}"; sleep 40; shot "52-locked"
    ok "screen says locked" '"locked": true, "needsKey": false' "$(u "${H}/backup status" 2>&1)"
    ok "nobody gets in without a password" "rong password" "$(raw --insecure-no-password)"
    ok "the password opens it" '"ok": true' "$(as testlock1 check)"
    ok "the recovery key opens it" '"ok": true' "$(as "${key}" check)"
    ok "a wrong password doesn't" '"ok": false' "$(as testlock2 check)"
    vm 'echo "after locking" > "$HOME/Documents/later.txt"'
    ok "still backs up by itself, no password asked" '"ok": true' "$(u "${H}/backup now" 2>&1)"
    ok "older backups are still there" '"home"' "$(u "${H}/backup dates" 2>&1)"
    ok "set a new password" '"ok": true' "$(as "newtest22" password)"
    ok "the old password stops working" '"ok": false' "$(as testlock1 check)"
    # The computer is gone. A new one, the drive, and the paper.
    vm "mkdir -p /tmp/oldpc; mv ~/.config/xora/backup.json ~/.config/xora/backup.key /tmp/oldpc/; rm -f ~/.local/state/xora/backup.json"
    ok "a new computer sees the old backups" "${name}" "$(u "${H}/backup found \$(lsblk -rno UUID,LABEL | awk '/Passport/{print \$1}')" 2>&1)"
    ok "and is asked for the password" '"needsKey": true' "$(u "${H}/backup dates --from ${name}" 2>&1)"
    hub backups 8; keys tab ret; sleep 6; shot "53-new-computer"
    keys tab tab tab tab ret; sleep 6; shot "54-asks-for-key"  # Look in the old backups
    keys tab; words "$(tr -d '-' <<< "${key}")"; keys ret; behind unlock "${key}" "${name}"; sleep 15; shot "55-old-files-on-new-computer"
    ok "the recovery key alone lets it in" '"home"' "$(u "${H}/backup dates --from ${name}" 2>&1)"
    local id; id="$(u "${H}/backup dates --from ${name}" 2> /dev/null | python3 -c 'import json,sys;print(json.load(sys.stdin)["dates"][0]["id"])')"
    ok "and brings a file back" '"ok": true' "$(u "${H}/backup restore ${id} ${HOMEDIR}/Documents/later.txt --from ${name}" 2>&1)"
    ok "the file is right" "after locking" "$(vm 'find $HOME/Restored -name later.txt -exec cat {} +')"
    vm "mv /tmp/oldpc/* ~/.config/xora/"
}

# A real update from start to finish: publish a slightly newer XORA to a
# private registry on this runner, let Software Update find it, install it by
# keyboard, restart, then go back. Only this test computer looks there.
wait_vm() { sleep 25; local i; for i in $(seq 1 30); do vm true && return 0; sleep 10; done; return 1; }
sign_in() { sleep 40; keys x o r a ret; sleep 45; }
update_tests() {
    echo "== A real update, and going back ==" >> "${R}"
    local repo="${IMAGE#ghcr.io/}"
    sign_in                                 # the speed check left it at the login screen
    skopeo inspect --no-creds "docker://${IMAGE}" > /dev/null 2>&1 &&
        echo "INFO  the published image is public (real computers can update)" >> "${R}" ||
        echo "INFO  the published image is PRIVATE: real computers can't update until it's made public" >> "${R}"
    sudo podman run -d --name reg --network host docker.io/library/registry:2 > /dev/null || { echo "FAIL  test registry" >> "${R}"; BUDGET_FAILED=1; return; }
    sleep 3
    sudo skopeo copy -q --dest-tls-verify=false "docker://${IMAGE}" "docker://localhost:5000/${repo}"
    printf 'FROM %s\nLABEL org.opencontainers.image.version="99.test"\nLABEL os.xora.whatsnew="Backups you can go back to by date|Copy iPhone photos with a cable"\nRUN touch /usr/share/xora/update-test\n' "${IMAGE}" > /tmp/Next
    mkdir -p /tmp/empty
    sudo podman build -q -t "localhost:5000/${repo}" -f /tmp/Next /tmp/empty &&
        sudo podman push -q --tls-verify=false "localhost:5000/${repo}"
    printf '[[registry]]\nprefix = "%s"\nlocation = "10.0.2.2:5000/%s"\ninsecure = true\n' "${IMAGE%%:*}" "${repo%%:*}" > /tmp/99-test.conf
    vm "cat > /tmp/99-test.conf" < /tmp/99-test.conf
    vm "echo xora | sudo -S cp /tmp/99-test.conf /etc/containers/registries.conf.d/99-test.conf" 2> /dev/null

    u "${H}/update check" > shots/update-found.json 2>&1
    ok "finds the new version" '"version": "99.test"' "$(cat shots/update-found.json)"
    hub update 25; shot "40-update-ready"
    keys tab ret; behind update; sleep 12; shot "41-updating"
    local i s; for i in $(seq 1 60); do
        s="$(u "${H}/update status" 2>&1)"; grep -q '"running": true' <<< "${s}" || break; sleep 10
    done
    echo "${s}" > shots/update-after.json; sleep 4; shot "42-restart-to-finish"
    vm "echo xora | sudo -S journalctl -u xora-update.service --no-pager 2>/dev/null | tail -40" > shots/update-log.txt
    ok "installed, waiting for a restart" '"waiting": {"version": "99.test"' "${s}"
    ok "not swapped in under the user" "no" "$(vm 'test -e /usr/share/xora/update-test && echo yes || echo no')"
    hub update 12; keys tab ret; behind restart   # Restart Now
    wait_vm; ok "new version is running" "yes" "$(vm 'test -e /usr/share/xora/update-test && echo yes || echo no')"
    ok "files are still there" "ruined it" "$(vm 'cat "$HOME/Documents/School [2026]/essay.txt"')"
    sign_in; hub update 20; shot "43-updated"
    keys tab tab tab tab ret; behind keep; sleep 8; shot "43b-kept"
    ok "Keep This Version keeps it" "true" "$(vm "rpm-ostree status --json" | python3 -c 'import json,sys; print(str(any(d.get("pinned") and d.get("booted") for d in json.load(sys.stdin)["deployments"])).lower())')"
    hub update 12
    keys tab tab tab ret; sleep 4; shot "44-go-back-asks-password"
    keys x o r a ret; behind go-back; sleep 12; shot "45-restart-to-go-back"
    ok "going back is set" '"goingBack": true' "$(u "${H}/update status" 2>&1)"
    vm "echo xora | sudo -S systemctl reboot" > /dev/null 2>&1
    wait_vm; ok "previous version is running again" "no" "$(vm 'test -e /usr/share/xora/update-test && echo yes || echo no')"
    ok "files survived going back" "ruined it" "$(vm 'cat "$HOME/Documents/School [2026]/essay.txt"')"
}
