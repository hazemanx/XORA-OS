#!/bin/bash
# Uses the XORA ISO the way a person would, on a pretend PC with Secure Boot
# on: start from it as a USB drive, look around, open the installer, install
# to the empty disk, unplug the USB, start the computer, make an account in
# the welcome screens and reach the desktop.
#   run.sh ISO OUTDIR
# The install itself is answered from a file (the clicks a person makes in the
# installer), but uses the same settings, copy and update source as the real one.
set -uo pipefail
ISO="$(realpath "$1")"; mkdir -p "$2"; OUT="$(realpath "$2")"
HERE="$(cd "$(dirname "$0")" && pwd)"
W="$(mktemp -d)"; R="${OUT}/result.txt"; : > "${R}"; BAD=0
ok() { echo "ok    $*" | tee -a "${R}"; }
bad() { echo "FAIL  $*" | tee -a "${R}"; BAD=1; }
note() { echo "note  $*" | tee -a "${R}"; }
QMP=/tmp/qmp.sock; QGA="${W}/qga.sock"; SLOW=1
qemu-img create -q -f qcow2 "${W}/disk.qcow2" 60G
# A second drive, from someone's old Windows PC. Nothing may ever change on it.
bash "${HERE}/../migrate/make-pc.sh" "${W}/old.img" > "${OUT}/old-drive.log" 2>&1 || { echo "couldn't make the old drive"; tail -5 "${OUT}/old-drive.log"; }
OLD="$(sha256sum < "${W}/old.img")"
if [[ "$(uname -m)" == aarch64 ]]; then
    # GitHub's ARM machines usually can't lend their processor: emulated, slow.
    CODE=/usr/share/AAVMF/AAVMF_CODE.fd; cp /usr/share/AAVMF/AAVMF_VARS.fd "${W}/vars.fd"
    if [[ -w /dev/kvm ]]; then M=(-machine virt,accel=kvm -cpu host); else M=(-machine virt -accel tcg,thread=multi -cpu max,pauth-impdef=on); SLOW=8; fi
    PC=(qemu-system-aarch64 "${M[@]}" -device virtio-gpu-pci,xres=1440,yres=900)
else
    CODE=/usr/share/OVMF/OVMF_CODE_4M.ms.fd; cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "${W}/vars.fd"
    PC=(qemu-system-x86_64 -machine q35,smm=on,accel=kvm -cpu host -global driver=cfi.pflash01,property=secure,value=on
        -device virtio-vga,xres=1440,yres=900)
fi

start() {   # start usb | start disk
    local usb=()
    [[ "$1" == usb ]] && usb=(-drive "file=${ISO},format=raw,if=none,id=usb,snapshot=on"
        -device "usb-storage,bus=xhci.0,drive=usb,removable=on,bootindex=0")
    rm -f "${QMP}" "${QGA}"
    "${PC[@]}" -smp 4 -m "${MEM:-8192}" \
        -drive if=pflash,format=raw,readonly=on,file="${CODE}" \
        -drive if=pflash,format=raw,file="${W}/vars.fd" \
        -device qemu-xhci,id=xhci -device usb-tablet,bus=xhci.0 -device usb-kbd,bus=xhci.0 "${usb[@]}" \
        -drive file="${W}/disk.qcow2",if=none,id=disk,cache=unsafe -device virtio-blk-pci,drive=disk,bootindex=1 \
        -drive file="${W}/old.img",format=raw,if=none,id=old -device virtio-blk-pci,drive=old \
        -display none \
        -nic user,model=virtio-net-pci -device virtio-rng-pci -device virtio-serial-pci \
        -chardev socket,path="${QGA}",server=on,wait=off,id=qga0 \
        -device virtserialport,chardev=qga0,name=org.qemu.guest_agent.0 \
        -serial file:"${OUT}/serial-$1.log" -qmp unix:"${QMP}",server=on,wait=off \
        -pidfile "${W}/pid" -daemonize
}
nap() { sleep $(( $1 * SLOW )); }
stop() { kill "$(cat "${W}/pid" 2>/dev/null)" 2>/dev/null; sleep 4; }
trap 'stop; rm -rf "${W}"' EXIT
qmp() { python3 "${HERE}/qga.py" qmp "${QMP}" "$1"; }
shot() { qmp "{\"execute\":\"screendump\",\"arguments\":{\"filename\":\"${OUT}/$1.png\",\"format\":\"png\"}}" || true; }
vm() { python3 "${HERE}/qga.py" exec "${QGA}" "$1" "$2"; }
answer() { local t=$SECONDS; until python3 "${HERE}/qga.py" ping "${QGA}"; do (( SECONDS - t > $1 )) && return 1; sleep 3; done; UP=$((SECONDS - t)); }
drive() { python3 "${HERE}/../../.github/scripts/vmctl.py" "$1" "${OUT}"; for f in "${OUT}"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done; }

echo "== 1. Start from the USB drive"
start usb
for i in 1 2 3 4 5 6; do sleep 5; shot "1-usb-start-${i}"; done
if answer $((420 * SLOW)); then ok "starts from USB (answered about $((UP + 30)) s after power-on)"; else
    shot 1-usb-stuck; bad "the USB drive never got to a running system"; tail -c 3000 "${OUT}/serial-usb.log"; exit 1; fi
if [[ "$(uname -m)" == x86_64 ]]; then
vm 60 'mokutil --sb-state' | tee -a "${R}"
vm 60 'mokutil --sb-state' | grep -q enabled && ok "Secure Boot is on, and XORA starts with it" || bad "Secure Boot wasn't on in this test"
fi
for _ in $(seq $((40 * SLOW))); do vm 30 'pgrep -u liveuser -x plasmashell' > /dev/null && break; sleep 5; done
vm 30 'pgrep -u liveuser -x plasmashell' > /dev/null && ok "desktop opens by itself, no password" || bad "no desktop on the USB"
nap 35; shot 2-welcome
vm 60 'pgrep -af live-welcome\|kdialog; free -m; df -h /run /var/tmp; cat /etc/anaconda/profile.d/xora.conf | head -5; systemctl --failed --no-pager' > "${OUT}/live.txt" 2>&1
vm 60 'pkill kdialog; true'; sleep 3; shot 3-try-it

if [[ -z "${ONLY_INSTALL:-}" ]]; then
echo "== 1b. Check This Computer"
U='uid=$(id -u liveuser); runuser -u liveuser -- env XDG_RUNTIME_DIR=/run/user/$uid DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$uid/bus systemd-run --user --quiet --collect'
if (( SLOW > 1 )); then sed -E "s/^wait .*/wait 60/" "${HERE}/check.txt" > "${W}/check.txt"; else cp "${HERE}/check.txt" "${W}/"; fi
drive "${W}/check.txt"
for _ in $(seq 20); do vm 90 "${U} --wait --pipe /usr/libexec/xora/migrate status" > "${OUT}/migrate.json" 2> /dev/null; grep -q '"busy": false, .*"made"' "${OUT}/migrate.json" && break; nap 3; done
if ! grep -q '"made"' "${OUT}/migrate.json"; then bad "clicking didn't make a report"
    vm 60 "${U} --wait --pipe /usr/libexec/xora/migrate drives; ${U} --wait --pipe /usr/libexec/xora/migrate look /dev/vdb; journalctl -b --no-pager | grep -iE 'udisks|polkit|migrate|ntfs' | tail -20" 2>&1 | tee "${OUT}/migrate-look.txt"
    vm 90 "${U} --wait --pipe /usr/libexec/xora/migrate status" > "${OUT}/migrate.json"; fi
if python3 "${HERE}/../migrate/expect.py" "${OUT}/migrate.json" "$(uname -m)" | tee "${OUT}/migrate-checks.txt"; [[ ${PIPESTATUS[0]} == 0 ]]; then ok "Check This Computer reads the old Windows drive and gets everything right"; else bad "the report about the old drive isn't right"; fi
vm 60 "${U} --wait --pipe /usr/libexec/xora/migrate machine" > "${OUT}/machine.json"
nap 4; shot 3b-the-report; vm 30 'pkill -x xora-hub; true'

echo "== 2. Open the installer"
vm 60 "${U} gtk-launch xora-install || ${U} liveinst"
nap 80; shot 4-installer
vm 60 'pgrep -af anaconda | head' | tee "${OUT}/installer-processes.txt"
grep -q anaconda "${OUT}/installer-processes.txt" && ok "the installer opens" || bad "the installer didn't open"
if [[ -f "${HERE}/installer.txt" ]]; then drive "${HERE}/installer.txt"; fi
vm 60 'tail -40 /tmp/anaconda.log; echo; pkill -f "anaconda|liveinst"; sleep 5; pkill -9 -f "anaconda|liveinst"; rm -rf /run/anaconda /tmp/anaconda*.log; true' > "${OUT}/installer-open.txt" 2>&1

fi   # ONLY_INSTALL
ARCH=pc; if [[ "$(uname -m)" == aarch64 ]]; then ARCH=arm
echo "== 2b. A laptop that needs files from its Windows"
vm 60 'cat /run/xora-laptop/state.json; systemctl is-enabled xora-laptop-files; cat /proc/device-tree/model'
vm 200 'mkdir -p /var/tmp/tree/gpu; printf "qcom/x1e80100/xora/test/xoratest.mbn\0" > /var/tmp/tree/gpu/firmware-name; XORA_TREE=/var/tmp/tree /usr/libexec/xora/laptop-files collect; /usr/libexec/xora/laptop-files warn; command -v dislocker-fuse' | tee "${OUT}/laptop.txt"
grep -q '"missing": \[\]' "${OUT}/laptop.txt" && ok "its own chip files are copied from Windows" || bad "the chip files weren't copied from Windows"
fi
echo "== 3. Install"
if [[ -n "${LOCKED:-}" ]]; then    # this branch's own closing steps, and its notes
    vm 60 "mkdir -p /run/t; base64 -d > /var/tmp/watch.sh <<< $(base64 -w0 "${HERE}/watch.sh"); systemd-run --quiet --unit=xl bash /var/tmp/watch.sh /dev/ttyS0"
    vm 60 "base64 -d > /etc/anaconda/profile.d/xora.conf <<< $(base64 -w0 installer/files/etc/anaconda/profile.d/xora.conf)"
    KS=/var/tmp/xora.ks; vm 60 "base64 -d > ${KS} <<< $(sed "s|@TRACK@|ghcr.io/hazemanx/xora-os-${ARCH}:preview|g" installer/xora.ks | base64 -w0)"
fi
vm 60 'cat > /var/tmp/test.ks <<EOF
cmdline
lang en_US.UTF-8
keyboard us
timezone America/New_York --utc
ignoredisk --only-use=vda
zerombr
clearpart --all --initlabel --drives=vda
autopart --type=btrfs --noswap
rootpw --lock
poweroff
%include '"${KS:-/usr/share/xora/installer/xora.ks}"'
# Only on this test computer: its helper may look at everything.
%post
sed "s#^ExecStart=#ExecStart=/usr/bin/env #" /usr/lib/systemd/system/qemu-guest-agent.service > /etc/systemd/system/qemu-guest-agent.service
%end
EOF
for p in $(pidof qemu-ga); do echo -1000 > /proc/$p/oom_score_adj; done
mkdir -p /run/t; systemd-run --quiet --unit=xt bash -c "dbus-run-session -- anaconda --cmdline --kickstart /var/tmp/test.ks > /run/t/out 2>&1; echo \$? > /run/t/rc"'
T0=$SECONDS; GONE=0; RC=none; PEAK=0; GAVEUP=""
while kill -0 "$(cat "${W}/pid")" 2> /dev/null && (( SECONDS - T0 < 2400 * (SLOW > 1 ? 5 : 1) )); do
    sleep 15
    if S="$(vm 40 'cat /run/t/rc 2>/dev/null || echo running; free -m | awk "/^Mem:/{print \$3}"; tail -n1 /run/t/out | cut -c1-110' 2>/dev/null)"; then
        GONE=0; RC="$(sed -n 1p <<< "$S")"; M="$(sed -n 2p <<< "$S")"; (( ${M:-0} > PEAK )) && PEAK=$M
        echo "$((SECONDS - T0))s mem ${M} MB: $(sed -n 3p <<< "$S")"; grep -q "will now terminate" <<< "$S" && GAVEUP=1; [[ "${RC}" != running ]] && { sleep 40; break; }
    else GONE=$((GONE + 1)); (( GONE > 5 )) && { RC=ended; break; }; fi
done
[[ -z "${GAVEUP}" ]] && ok "the installer finished without an error" || bad "the installer ended with an error"
note "install took $((SECONDS - T0)) s, memory peak ${PEAK} MB"
kill -0 "$(cat "${W}/pid")" 2> /dev/null && { shot 5-after-install; bad "the install didn't finish by itself"
vm 60 'tail -150 /run/t/out; echo ----; cat /tmp/anaconda.log /tmp/program.log 2>/dev/null | tail -300' > "${OUT}/install.log" 2>&1; }
stop

echo "== 4. What's on the disk now"
sudo modprobe nbd max_part=16; sudo qemu-nbd -r -c /dev/nbd0 "${W}/disk.qcow2"; sleep 3
if [[ -n "${LOCKED:-}" ]]; then    # only readable with the one-time key the installer left
  P="$(lsblk -nrpo NAME,FSTYPE /dev/nbd0 | awk '$2=="crypto_LUKS"{print $1; exit}')"
  [[ -n "$P" ]] && ok "the installer locked the drive" || bad "the drive isn't locked"
  mkdir -p "${W}/b"; for p in /dev/nbd0p*; do sudo mount -o ro,noload "$p" "${W}/b" 2> /dev/null || continue; sudo test -s "${W}/b/xora-first-start.key" && sudo cp "${W}/b/xora-first-start.key" "${W}/once"; sudo cat "${W}"/b/loader/entries/*.conf 2> /dev/null | grep ^options; sudo umount "${W}/b"; done
  sudo cryptsetup open --readonly --key-file "${W}/once" "$P" xl && ok "the one-time key opens it" || { bad "no working one-time key"; sed -n "/XORADRIVE/,\$p" "${OUT}/serial-usb.log" | cut -c1-400 | tail -230; exit 1; }
fi
{ sudo lsblk -o NAME,SIZE,FSTYPE,LABEL /dev/nbd0
  mkdir -p "${W}/m"; for p in /dev/nbd0p* /dev/mapper/xl; do
    [[ -b "$p" ]] || continue
    if sudo mount -o ro "$p" "${W}/m" 2>/dev/null; then echo "== $p"; sudo find "${W}/m" -maxdepth 4 \( -name '*.origin' -o -name '*.efi' -o -path '*loader/entries*' \); sudo find "${W}/m" -name 'xoratest.mbn' -path '*etc/firmware*' ; sudo find "${W}/m" -maxdepth 6 -name '*.origin' -exec cat {} +; sudo du -sh "${W}/m"; sudo umount "${W}/m"; fi; done
} > "${OUT}/disk.txt" 2>&1
sudo cryptsetup close xl 2> /dev/null; sudo qemu-nbd -d /dev/nbd0 > /dev/null; sleep 2
cat "${OUT}/disk.txt"
grep -qE 'xora-os-(pc|arm):preview' "${OUT}/disk.txt" && ok "XORA is on the disk and gets updates from its own source" || bad "no XORA install found on the disk"

[[ $ARCH == arm ]] && { grep -q "etc/firmware/qcom/x1e80100/xora/test/xoratest.mbn" "${OUT}/disk.txt" && ok "and they're on the new computer" || bad "the chip files didn't reach the new computer"; }

echo "== 5. Unplug the USB and start the computer"
start disk
for i in 1 2 3 4 5 6 7 8; do sleep 5; shot "6-first-start-${i}"; done
answer $((240 * SLOW)) && ok "the installed computer starts by itself (Secure Boot on)" || bad "the installed computer didn't answer"
[[ -n "${UNTIL_START:-}" ]] && { nap 20; shot 7-first-screen; vm 90 "cat /proc/cmdline; systemctl --failed --no-pager" | tee "${OUT}/installed.txt"; exit "${BAD}"; }
if (( SLOW > 1 )); then   # emulated: the setup screens need about ten minutes to appear
    for _ in $(seq 60); do vm 60 'loginctl list-sessions --no-legend | grep seat0' && break; sleep 20; done; sleep 900
fi
nap 40; shot 7-first-screen
[[ -f "${HERE}/wizard.txt" ]] && { if (( SLOW > 1 )); then awk '/^wait /{print "wait", $2*12; next} {print}' "${HERE}/wizard.txt" > "${W}/wizard.txt"; else cp "${HERE}/wizard.txt" "${W}/"; fi; drive "${W}/wizard.txt"; }
vm 90 'mokutil --sb-state; systemctl get-default; ls -l /etc/systemd/system/default.target; bootc status; systemctl --failed --no-pager; cat /etc/fstab; systemd-analyze; free -m; df -h / /var /boot; ls -l /etc/plasma-setup-done; getent passwd | tail -3; ls /var/home; loginctl list-sessions; cat /etc/os-release | head -4; hostname' > "${OUT}/installed.txt" 2>&1
cat "${OUT}/installed.txt"
if [[ -f "${HERE}/wizard.txt" ]]; then
    # (The test's way in may not look at other people's programs, so it asks
    # whether that account is signed in at the screen; the picture shows the rest.)
    vm 60 'loginctl list-sessions --no-legend | grep -E "^ *[0-9a-z]+ +1000 +[a-z]+ +seat0 .*user"' && ok "account made in the welcome screens, and the desktop is up" || bad "didn't reach the desktop on the installed computer"
    nap 60; shot 9-installed-desktop
fi
if [[ -n "${LOCKED:-}" ]] && vm 15 true; then
    echo "== 6. The lock, from now on"
    vm 60 '/usr/libexec/xora/drive-lock status; ls -lZ /var/lib/xora/drive /boot/*.key; cat /proc/cmdline; journalctl -b --no-pager | grep -E "xora-drive|avc.*denied" | tail -20' | tee "${OUT}/lock.txt"
    grep -q '"firstStart": false' "${OUT}/lock.txt" && ok "the drive has the password from the welcome screens" || bad "the drive never got the password"
    B="$(vm 30 'cat /proc/sys/kernel/random/boot_id')"; vm 30 'systemctl reboot' || true; sleep 50; shot 10-asks
    vm 15 true && bad "it started without asking" || ok "asks for the password at start-up"
    printf 'type not-this-one\nwait 1\nkey ret\nwait 12\nshot 10a-wrong\n' > "${W}/t"; drive "${W}/t"; vm 15 true && bad "a wrong password opened it" || ok "a wrong password is refused"
    printf 'type xora-test-1\nwait 1\nkey ret\n' > "${W}/t"; drive "${W}/t"
    answer 240 && [[ "$(vm 30 'cat /proc/sys/kernel/random/boot_id')" != "$B" ]] && ok "the right password opens it" || bad "the right password didn't open it"
    nap 30; printf 'type xora-test-1\nwait 1\nkey ret\n' > "${W}/t"; drive "${W}/t"; nap 45; shot 11-after
    vm 60 'loginctl list-sessions --no-legend | grep -E "^ *[0-9a-z]+ +1000 +[a-z]+ +seat0 .*user"' && ok "signing in reaches the desktop on the locked computer" || bad "no desktop after the lock"
fi
stop
[[ "$(sha256sum < "${W}/old.img")" == "${OLD}" ]] && ok "the old drive is byte for byte the same, after all of this" || bad "something changed on the old drive"
exit "${BAD}"
