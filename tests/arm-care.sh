#!/bin/bash
# The PC's feature checks (care.sh, more.sh, a real update) on an emulated ARM
# computer, with every wait stretched.   arm-care.sh care|more|update OUT IMAGE
PART="$1"; OUT="$PWD/$2"; IMAGE="$3"; source tests/steady/vm.sh; eval "$(declare -f shot | sed "1s/shot/real_shot/")"; ln -sfn "$OUT" shots
sudo podman pull -q "$IMAGE" || exit 1; D=$(mktemp -d); cp test/key.pub "$D/"
cp system_files/usr/lib/systemd/system.conf.d/50-xora-steady.conf "$D/steady.conf"
cat > "$D/C" <<E2
FROM $IMAGE
COPY steady.conf /usr/lib/systemd/system.conf.d/50-xora-steady.conf
RUN touch /etc/plasma-setup-done && systemctl disable plasma-setup.service
E2
sudo podman build -q -t localhost/xora-care -f "$D/C" "$D" || exit 1
REF="$IMAGE" make_disk localhost/xora-care; power_on
SLOW=3; [[ $A == aarch64 ]] || SLOW=1
sleep() { command sleep "$(python3 -c "print($1*$SLOW)")"; }
# The person and "setup is done" are made here, on the running computer, so an update keeps them.
wait_up 300 || { shot no-answer; tail -40 "$OUT/serial.log"; exit 1; }
vm 'useradd -m -G wheel xora && echo xora:xora | chpasswd; echo done > /etc/plasma-setup-done; systemctl mask plasma-setup.service
    mkdir -p /etc/systemd/system.conf.d; cp /usr/lib/systemd/system.conf.d/50-xora-steady.conf /etc/systemd/system.conf.d/
    install -d -m 700 -o xora -g xora /var/home/xora/.ssh; cat > /var/home/xora/.ssh/authorized_keys; chown xora:xora /var/home/xora/.ssh/authorized_keys; chmod 600 /var/home/xora/.ssh/authorized_keys; restorecon -R /var/home/xora
    getent passwd xora; sync' < test/key.pub
# Restart the whole computer, as a real one starts with its account already made.
# Restarting only the sign-in screen left it black (2026-12-31).
FIRST="$(boot_id)"; vm 'systemctl reboot' || true
wait_new_boot "$FIRST" 300 || { shot no-restart; tail -40 "$OUT/serial.log"; exit 1; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=20 -o ServerAliveCountMax=9 -o ConnectTimeout=40 xora@localhost "$@"; }
for _ in $(seq 60); do vm true && break; sleep 2; done; vm true || { shot no-answer; tail -40 "$OUT/serial.log"; exit 1; }
source tests/care.sh; source tests/more.sh
# The screens are tried on the PC. Here, the same work is done by what's behind
# the buttons: this computer needs minutes for what takes a real one a second.
press() { local k; for k in "$@"; do mon "sendkey ${k}"; command sleep 2; done; }
keys() { :; }; words() { :; }; point() { :; }; hub() { :; }; shot() { :; }
runfile() { vm "cat > /tmp/b.sh; chmod +x /tmp/b.sh; systemd-run --user --quiet --wait --pipe --collect /tmp/b.sh" <<< "$1"; }
root() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=40 root@localhost "$@"; }
behind() {
  echo "behind $1:"
  case "$1" in
    auto-on) root "$H/update-root auto-on" ;; auto-off) u "$H/update auto off" ;;
    choose) U="$(vm "lsblk -rno UUID,LABEL | awk '/Passport/{print \$1}'")"; u "$H/backup choose $U" ;;
    first-backup) u "$H/backup now" ;;
    archive) runfile "#!/bin/bash
exec $H/backup archive \"\$HOME/Videos/Road Trip\"" ;;
    save-key) K="$(u "$H/backup newkey" | grep -oE '([0-9A-Z]{4}-){5}[0-9A-Z]{4}')"; as "$K" savekey ;;
    lock) as "$(printf 'testlock1\n%s\n%s' "$2" "$(tail -c 10 <<< "$2")")" lock ;;
    unlock) as "$2" "unlock --from $3" ;;
    update) u "$H/update install" ;;
    restart) vm "systemd-run --user --quiet --collect $H/update restart" ;;
    keep) root "$H/update-root keep" ;; go-back) u "$H/update status" > /dev/null; root "$H/update-root rollback" ;;
    quickshare) for _ in $(seq 30); do u "$H/nearby status" 2>/dev/null | grep -q '"quickshare": true' && break; command sleep 10; done ;;
    accept) local a; for _ in $(seq 40); do a="$(u "$H/nearby status" 2>/dev/null | python3 -c "import json,sys;print(next((j['id'] for j in json.load(sys.stdin)['jobs'] if j['state']=='asking'),''))" 2>/dev/null)"; [[ -n "$a" ]] && break; command sleep 8; done
      u "$H/nearby answer $a accept"; command sleep 30 ;;
    windows) vm "systemd-run --user --quiet --collect $H/windows-apps install" ;;
  esac; } >> "$OUT/behind.txt" 2>&1
# Only a real click can answer these; the PC test does.
eval "$(declare -f ok | sed '1s/ok/said/')"; PATIENCE=90
ok() { case "$1" in "cancelled password"*|"double-clicking"*|"what was double-clicked"*|"Speed Test times opening"*) echo "SKIP  $1 (needs real clicks or a real screen)" >> "${R}" ;; *) said "$@" ;; esac; }
signed() { vm 'pgrep -u xora -x plasmashell' > /dev/null; }
bid() { vm cat /proc/sys/kernel/random/boot_id; }
wait_vm() { local i b; for i in $(seq 90); do b="$(bid)"; [[ -n "$b" && "$b" != "$LAST" ]] && { LAST="$b"; return 0; }; sleep 3; done; return 1; }
sign_in() { local i j; for i in $(seq 60); do vm 'pgrep -x kwin_wayland' > /dev/null && break; sleep 2; done; sleep 15
  for i in 1 2 3 4; do signed && break; press x o r a ret; for j in $(seq 30); do signed && break; sleep 2; done; done; sleep 15; signed; }
why_not() { root 'loginctl list-sessions --no-pager; systemctl status display-manager --no-pager -l | head -40
  ps -eo user,pid,etimes,comm | grep -E "kwin|plasma|ksmserver|startplasma"; coredumpctl list --no-pager | tail; ausearch -m avc -ts boot 2>/dev/null | tail -20
  journalctl -b --no-pager -o short-monotonic | grep -iE "plasmalogin|kwin|plasma|pam_|logind|drm|avc|segfault|timed out|failed" | tail -250'; }
eval "$(declare -f real_shot | sed "1s/real_shot/picture/")"; sign_in && echo "signed in after $SECONDS s" || { picture not-signed-in; why_not > "$OUT/sign-in-log.txt" 2>&1; echo "FAIL  sign in"; tail -60 "$OUT/sign-in-log.txt"; exit 1; }; picture 2-desktop; LAST="$(bid)"
vm "kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false; kwriteconfig6 --file kscreenlockerrc --group Daemon --key Timeout 0; for g in Display; do kwriteconfig6 --file powerdevilrc --group AC --group \$g --key DimDisplayWhenIdle false; kwriteconfig6 --file powerdevilrc --group AC --group \$g --key TurnOffDisplayWhenIdle false; done; kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0; systemctl --user restart plasma-powerdevil.service; dbus-send --session --dest=org.freedesktop.ScreenSaver --type=method_call /ScreenSaver org.kde.screensaver.configure" > /dev/null 2>&1
case "$PART" in
  care) root 'systemctl mask --now xora-first-boot-apps.timer'
    # The pretend Android phone, as screenshots.yml makes it for the PC.
    vm 'set -e; P=/tmp/fake-phone/Internal; mkdir -p $P/DCIM/Camera $P/Download $P/Music $P/DCIM/.thumbnails; echo a > $P/DCIM/Camera/IMG_1.jpg; echo b > $P/DCIM/Camera/IMG_2.jpg; echo c > $P/Download/report.pdf; echo d > $P/Music/song.flac; echo t > $P/DCIM/.thumbnails/x'
    care_tests ;;
  store) root 'flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo'; root 'flatpak remotes; cat /var/lib/xora/first-boot-apps.done; systemctl list-units "xora-first*" --all --no-legend'
    echo "== Get Apps ==" >> "$OUT/care.txt"
    ok "the list is there" '"name": "GIMP"' "$(u "$H/get-apps status" 2>&1)"
    # GIMP: HandBrake isn't made for ARM.
    ok "gets an app" '"ok": true' "$(u "$H/get-apps get gimp" 2>&1)"
    ok "it's installed" "org.gimp.GIMP" "$(vm 'flatpak list --app --columns=application')"
    ok "removes it" "was removed" "$(u "$H/get-apps remove gimp" 2>&1)" ;;
  update) vm 'echo xora | sudo -S systemctl mask xora-first-boot-apps.timer' 2> /dev/null
    vm 'mkdir -p "$HOME/Documents/School [2026]"; echo "ruined it" > "$HOME/Documents/School [2026]/essay.txt"'; update_tests ;;
  more) # the Office app is needed first; it installs itself two minutes after the first start
    root 'systemctl start --no-block xora-first-boot-apps.service'   # its timer is switched off in tests
    for _ in $(seq 120); do vm "test -e /var/lib/xora/first-boot-apps.done" && break; command sleep 30; done; vm "flatpak list --app --columns=application,size"
    vm "mkdir -p ~/Send-docs/tmp"; for f in letter.docx sales.xlsx deck.pptx; do vm "cat > ~/Send-docs/$f" < "tests/files/$f"; done
    more_tests ;;
esac
for f in "$OUT"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done
vm 'systemctl --failed --no-legend; systemctl --user --failed --no-legend; coredumpctl list --no-pager 2>/dev/null | tail; free -m | head -2'
cat "$OUT/care.txt"; echo "$(grep -c ^PASS "$OUT/care.txt") passed, $(grep -c ^FAIL "$OUT/care.txt") failed, $((SECONDS / 60)) min"
! grep -q ^FAIL "$OUT/care.txt"
