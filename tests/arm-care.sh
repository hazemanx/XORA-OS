#!/bin/bash
# The PC's feature checks (care.sh, more.sh, a real update) on an emulated ARM
# computer, with every wait stretched.   arm-care.sh care|more|update OUT IMAGE
PART="$1"; OUT="$PWD/$2"; IMAGE="$3"; source tests/steady/vm.sh; ln -sfn "$OUT" shots
sudo podman pull -q "$IMAGE" || exit 1; D=$(mktemp -d); cp test/key.pub "$D/"
cat > "$D/C" <<E2
FROM $IMAGE
COPY key.pub /tmp/key.pub
RUN useradd -m -G wheel xora && echo xora:xora | chpasswd && H=\$(getent passwd xora | cut -d: -f6) && mkdir -p -m 700 \$H/.ssh && cp /tmp/key.pub \$H/.ssh/authorized_keys && rm /tmp/key.pub && chown -R xora:xora \$H && touch /etc/plasma-setup-done && systemctl disable plasma-setup.service; getent passwd xora
E2
sudo podman build -q -t localhost/xora-care -f "$D/C" "$D" || exit 1
REF="$IMAGE" make_disk localhost/xora-care; power_on
SLOW=6; [[ $A == aarch64 ]] || SLOW=1
sleep() { command sleep "$(python3 -c "print($1*$SLOW)")"; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=20 -o ServerAliveCountMax=9 -o ConnectTimeout=40 xora@localhost "$@"; }
for _ in $(seq 60); do vm true && break; sleep 2; done; vm true || { shot no-answer; tail -40 "$OUT/serial.log"; exit 1; }
source tests/care.sh; source tests/more.sh
# This computer needs a minute and a half before a new window has its buttons.
hub() { vm "pkill -x xora-hub"; sleep 1; local i
  [[ "$1" == backups ]] && for i in $(seq 40); do vm "systemd-run --user --quiet --wait --pipe --collect $H/backup status" 2> /dev/null | grep -q '"running": true' || break; command sleep 15; done
  vm "systemd-run --user --quiet --collect /usr/libexec/xora/xora-hub $1"; command sleep $((SLOW > 1 ? (${2:-6} * SLOW > 100 ? ${2:-6} * SLOW : 100) : ${2:-6})); }
eval "$(declare -f shot | sed '1s/shot/picture/')"; shot() { [[ $SLOW == 1 ]] || command sleep 20; picture "$1"; }
signed() { vm 'pgrep -u xora -x plasmashell' > /dev/null; }
bid() { vm cat /proc/sys/kernel/random/boot_id; }
wait_vm() { local i b; for i in $(seq 90); do b="$(bid)"; [[ -n "$b" && "$b" != "$LAST" ]] && { LAST="$b"; return 0; }; sleep 3; done; return 1; }
sign_in() { local i j; for i in $(seq 60); do vm 'pgrep -x kwin_wayland' > /dev/null && break; sleep 2; done; sleep 15
  for i in 1 2 3 4; do signed && break; keys x o r a ret; for j in $(seq 12); do signed && break; sleep 2; done; done; sleep 15; signed; }
sign_in && echo "signed in after $SECONDS s" || { shot not-signed-in; echo "FAIL  sign in"; exit 1; }; shot 2-desktop; LAST="$(bid)"
vm "kwriteconfig6 --file kscreenlockerrc --group Daemon --key Autolock false; kwriteconfig6 --file kscreenlockerrc --group Daemon --key Timeout 0; for g in Display; do kwriteconfig6 --file powerdevilrc --group AC --group \$g --key DimDisplayWhenIdle false; kwriteconfig6 --file powerdevilrc --group AC --group \$g --key TurnOffDisplayWhenIdle false; done; kwriteconfig6 --file powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0; systemctl --user restart plasma-powerdevil.service; dbus-send --session --dest=org.freedesktop.ScreenSaver --type=method_call /ScreenSaver org.kde.screensaver.configure" > /dev/null 2>&1
case "$PART" in
  care) care_tests ;;
  update) vm 'echo xora | sudo -S systemctl mask xora-first-boot-apps.timer' 2> /dev/null; update_tests ;;
  more) # the Office app is needed first; it installs itself two minutes after the first start
    for _ in $(seq 120); do vm "test -e /var/lib/xora/first-boot-apps.done" && break; command sleep 30; done; vm "flatpak list --app --columns=application,size"
    vm "mkdir -p ~/Send-docs/tmp"; for f in letter.docx sales.xlsx deck.pptx; do vm "cat > ~/Send-docs/$f" < "tests/files/$f"; done
    more_tests ;;
esac
for f in "$OUT"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done
vm 'systemctl --failed --no-legend; systemctl --user --failed --no-legend; coredumpctl list --no-pager 2>/dev/null | tail; free -m | head -2'
cat "$OUT/care.txt"; echo "$(grep -c ^PASS "$OUT/care.txt") passed, $(grep -c ^FAIL "$OUT/care.txt") failed, $((SECONDS / 60)) min"
! grep -q ^FAIL "$OUT/care.txt"
