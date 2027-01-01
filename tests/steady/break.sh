#!/bin/bash
# Breaks XORA on purpose: a crash, a hang, updates that work and updates that
# don't, going back, and a kept version.   break.sh OUT IMAGE
OUT="$1"; BASE="$2"; NAME=xora-steady; REF=ghcr.io/hazemanx/$NAME:preview; source "$(dirname "$0")/vm.sh"
sudo podman pull -q "$BASE"; sudo podman run -d --name reg --network host docker.io/library/registry:2 > /dev/null; sleep 3
SLOW=1; GIVE=120; [[ $A == aarch64 ]] && { SLOW=6; GIVE=600; }
D=$(mktemp -d); cp -r system_files "$D/files"
WAIT="$(sed -n "s/^$A //p" "$(dirname "$0")/wait" 2>/dev/null)"; WAIT="${WAIT:-3min}"; sed -i "s/^RuntimeWatchdogSec=.*/RuntimeWatchdogSec=$WAIT/" "$D/files/usr/lib/systemd/system.conf.d/50-xora-steady.conf"; echo "watchdog wait: $WAIT"   # compare waits
LEAST=90; [[ "$WAIT" == 1min ]] && LEAST=30   # "still here" goes out at half the wait, so half can already be gone
printf '[Service]\nEnvironment=XORA_GIVE_UP=%s\n' $GIVE > "$D/t.conf"
printf '[[registry]]\nprefix = "ghcr.io/hazemanx/%s"\nlocation = "10.0.2.2:5000/%s"\ninsecure = true\n' $NAME $NAME > "$D/reg.conf"
image() { # version, extra line for the build
  printf 'FROM %s\nLABEL org.opencontainers.image.version="%s"\nRUN echo %s > /usr/share/xora/steady-test\n%s\n' "$FROM" "$1" "$1" "$2" > "$D/C"
  sudo podman build -q -t localhost/$NAME:"$1" -f "$D/C" "$D" > /dev/null || { echo "FAIL  building $1"; exit 1; }; }
publish() { sudo podman push -q --tls-verify=false localhost/$NAME:"$1" localhost:5000/$NAME:preview; }
FROM="$BASE"; image one 'COPY files/usr/ /usr/
COPY reg.conf /etc/containers/registries.conf.d/99-test.conf
COPY t.conf /usr/lib/systemd/system/xora-trial.service.d/t.conf
RUN systemctl enable xora-steady.service xora-trial.service && systemctl --global enable xora-steady-notice.service'
sudo podman run --rm localhost/$NAME:one bash -c 'systemctl is-enabled xora-steady xora-trial; ls /usr/lib/bootc/kargs.d; ls -l /usr/libexec/xora/steady' || exit 1
FROM=localhost/$NAME:one; image two; image three
image nodesktop 'RUN rm /usr/bin/kwin_wayland /usr/bin/kwin_wayland_wrapper'
image nostart 'RUN K=$(ls /usr/lib/modules | tail -1) && head -c 4000000 /dev/urandom > /usr/lib/modules/$K/initramfs.img'
make_disk localhost/$NAME:one; power_on; wait_up 300 || { echo "FAIL  first start"; tail -50 "$OUT/serial.log"; shot stuck; exit 1; }
running() { vm cat /usr/share/xora/steady-test; }
last() { local i o; for i in $(seq 20); do o="$(vm 'cat /run/xora-last.json 2>/dev/null; echo read')"; [[ "$o" == *read ]] && { echo "${o%read}" | grep . ; return; }; sleep 5; done; echo "no answer"; }   # a dropped connection isn't "nothing"
tries() { vm 'grub2-editenv /boot/grub2/xora.env list 2>/dev/null'; }
ONLY="$(cat "$(dirname "$0")/only" 2>/dev/null)"; want() { [[ -z "$ONLY" || " $ONLY " == *" $1 "* ]]; }   # parts to run; empty means all
settle() { sleep $((25 * SLOW)); }
now_id() { local i b; for i in $(seq 30); do b="$(boot_id)"; [[ -n "$b" ]] && { echo "$b"; return; }; sleep 5; done; echo unknown; }   # never empty: empty looks like a new start
again() { local b; b="$(now_id)"; [[ "$b" == unknown ]] && return 1; vm "$1" > /dev/null 2>&1; wait_new_boot "$b" "${2:-$((60 * SLOW))}"; }
[[ "$(running)" == one ]] && ok "starts" || bad "starts"; vm 'cat /proc/cmdline; sysctl kernel.panic kernel.softlockup_panic kernel.watchdog_thresh; systemctl show -p RuntimeWatchdogUSec; systemctl --failed --no-legend; df -m /boot | tail -1'
if want stops; then settle; [[ -z "$(last)" ]] && ok "nothing to say after a normal first start" || bad "said: $(last)"
again 'systemctl reboot' && settle && [[ -z "$(last)" ]] && ok "nothing to say after a normal restart" || bad "after a normal restart: $(last)"
echo "=== crash"; T=$SECONDS; again 'sync; echo 1 > /proc/sys/kernel/sysrq; echo c > /proc/sysrq-trigger' && ok "a crashed system restarts by itself ($((SECONDS - T)) s until it answers)" || { bad "still down after a crash"; shot crash; mon system_reset; wait_up; }
settle; last | grep -qE 'froze|sudden' && ok "and says so: $(last)" || bad "said nothing after a crash"
froze() { tr -d '\r' < "$OUT/serial.log" | grep -ca "xora-test: $1"; }
freeze() { # stamp, what to do, least seconds, name: counts only if the console has the stamp and the restart wasn't too quick
  local f b n r=1 t=$SECONDS; f="$(froze "$1")"; b="$(now_id)"; vm "sync; echo '<0>xora-test: $1' > /dev/kmsg; $2" > /dev/null 2>&1
  while (( SECONDS - t < 1200 )); do n="$(boot_id)"; [[ -n "$n" && "$n" != "$b" ]] && { r=0; break; }; sleep 5; done; t=$((SECONDS - t)); echo "$1: $f -> $(froze "$1")"
  # After a total freeze the chip must have done it, not a panic.
  [[ "$1" == "total freeze" ]] && tr -d '\r' < "$OUT/serial.log" | sed -n '/xora-test: total freeze/,$p' | grep -aqE 'Kernel panic|soft lockup' && { bad "a panic restarted it, not the watchdog"; return; }
  [[ $r == 0 && "$b" != unknown && "$(froze "$1")" -gt "$f" && $t -ge $3 ]] && ok "$4 ($t s until it answers)" || { bad "$4 (result $r, $t s)"; shot hang; mon system_reset; wait_up 200; }; }
echo "=== the core of the system crashes"; freeze "core crash" 'kill -SEGV 1' 10 "it restarts by itself"
settle; last | grep -qE 'froze|sudden' && ok "and says so" || bad "said nothing after a core crash"
# Every processor kept busy above everything else: the system can't say "still here", so the chip has to act.
echo "=== hang"; vm 'wdctl 2>&1 | head -3'
freeze "total freeze" 'sysctl -qw kernel.sched_rt_runtime_us=-1; for f in /sys/kernel/debug/sched/fair_server/cpu*/runtime; do echo 0 > $f; done; for i in $(seq $(nproc)); do setsid chrt -f 99 sh -c "while :; do :; done" > /dev/null 2>&1 < /dev/null & done; sleep 1' "$LEAST" "a hung system is restarted by the watchdog"
settle; last | grep -qE 'froze|sudden' && ok "and says so" || bad "said nothing after a hang"
echo "=== power cut"; b="$(now_id)"; mon system_reset; wait_new_boot "$b" $((60 * SLOW)); settle; last | grep -q sudden && ok "a power cut is noticed" || bad "power cut not noticed: $(last)"
fi
update() { publish "$1"; vm 'systemctl start xora-update.service' ; vm 'cat /run/xora-update.json; bootc status --json' | grep -oE '"phase":"[a-z]+"|"staged":(null|.)' | tr '\n' ' '; }
echo "=== keep"; vm '/usr/libexec/xora/update-root keep; /usr/libexec/xora/update status' | grep -oE '"kept": \{[^}]*\}' | grep -q '"booted": true' && ok "keeps the running version" || bad "keep"
if want updates; then echo "=== a good update"; update two; echo "tries: $(tries)"; [[ "$(tries)" == xora_tries=3 ]] && ok "an update gets three tries" || bad "not armed"
again 'systemctl reboot' $((90 * SLOW)); [[ "$(running)" == two ]] && ok "the update is running, tries left: $(tries)" || bad "running $(running)"
for _ in $(seq 40); do [[ -z "$(tries)" ]] && break; sleep $((5 * SLOW)); done; [[ -z "$(tries)" ]] && vm '! test -e /var/lib/xora/steady/trial.json' && ok "and is accepted once the screen is up" || { bad "never accepted"; vm 'journalctl -b -u xora-trial -u xora-steady --no-pager | tail -20; systemctl is-active graphical.target; ps -eo uid,comm | grep -E "kwin|plasma"'; }
fi; GOOD="$(running)"
bad_update() { # version, what
  echo "=== $2"; update "$1"; vm 'systemctl enable xora-update-auto.timer' 2> /dev/null; T=$SECONDS; vm 'systemctl reboot'; sleep 20
  local i r=""; for i in $(seq $(( (${ONLY:+100} + 0 ? 100 : 240) * SLOW))); do r="$(running)"; [[ "$r" == "$GOOD" ]] && last | grep -q went-back && break; [[ $i == 40 ]] && shot "$1"; sleep 5; done
  [[ "$r" == "$GOOD" ]] && ok "$2: went back by itself in $((SECONDS - T)) s" || { bad "$2: running '${r}'"; shot "$1-stuck"; vm 'journalctl -b -u xora-trial -u xora-steady --no-pager | tail -20; systemctl status xora-trial --no-pager; cat /var/lib/xora/steady/trial.json; systemctl is-active graphical.target; ps -eo pid,uid,etimes,comm,args | grep -iE "kwin|plasma|login" | cut -c1-150; systemctl list-jobs'; return; }
  echo "   says: $(last)"; settle; [[ "$(vm 'rpm-ostree status --json | python3 -c "import json,sys;print(json.load(sys.stdin)[\"deployments\"][0][\"booted\"])"')" == True && -z "$(tries)" ]] && ok "and stays there" || { bad "not settled: $(tries)"; vm 'ostree admin status; journalctl -b -u xora-steady --no-pager | tail'; }
  [[ "$(vm 'systemctl is-enabled xora-update-auto.timer')" == disabled ]] && ok "automatic updates are off" || bad "automatic updates still on"
  vm '/usr/libexec/xora/update check' | grep -q "didn't start properly" && ok "the same bad version isn't offered again" || bad "offered again: $(vm '/usr/libexec/xora/update status' | cut -c1-400)"; }
vm 'mkdir -p /var/home/me; echo mine > /var/home/me/song'
want nodesktop && bad_update nodesktop "an update without a working screen"
want nostart && bad_update nostart "an update that can't start at all"
if want kept; then echo "=== kept version"; update three; again 'systemctl reboot' $((90 * SLOW)); [[ "$(running)" == three ]] && ok "the next good update still installs" || bad "running $(running)"
vm 'ostree admin status; df -m /boot | tail -1; /usr/libexec/xora/update-root use-kept'; again 'systemctl reboot' $((90 * SLOW)); [[ "$(running)" == one ]] && ok "back to the kept version, two updates later" || bad "running $(running)"
fi
[[ "$(vm cat /var/home/me/song)" == mine ]] && ok "files are as they were" || bad files; vm 'cat /var/lib/xora/steady/history.json'; echo
exit $BAD
