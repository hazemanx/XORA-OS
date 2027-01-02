#!/bin/bash
# A locked XORA computer, from its very first start: opens by itself once, takes
# the password made in the welcome screens, then asks for it at every start.
#   start.sh OUTDIR IMAGE
set -uo pipefail
mkdir -p "$1"; OUT="$(realpath "$1")"; BASE="$2"
sed "s/-device virtio-gpu-pci,xres/-device $([[ $(uname -m) == aarch64 ]] && echo virtio-gpu-pci || echo virtio-vga),xres/" tests/steady/vm.sh > /tmp/vm.sh; . /tmp/vm.sh
SLOW=1; [[ $A == aarch64 ]] && SLOW=8
H=/usr/libexec/xora/drive-lock
wait_new_boot() { local t=$SECONDS b; while (( SECONDS - t < 300 * (SLOW > 1 ? 5 : 1) )); do b="$(boot_id)"; [[ -n "$b" && "$b" != "$1" ]] && return 0; sleep 5; done; return 1; }
REF=ghcr.io/hazemanx/xora-locked:preview      # only on this machine: a pretend update server
sudo podman run -d --name reg --network host docker.io/library/registry:2 > /dev/null
publish() { sudo podman push -q --tls-verify=false "$1" localhost:5000/xora-locked:preview; }
MAKE="bash /tmp/w/start-files.sh"; [[ $A == aarch64 ]] && MAKE="XORA_LEAVE_OUT='nouveau amdgpu radeon i915 xe qcom_q6v5_pas' bash /tmp/w/start-files.sh && bash /tmp/w/parts/arm-laptops.sh"
cat > /tmp/Lock <<F
FROM $BASE
COPY system_files/usr /usr
COPY build_files/85-drive-lock.sh build_files/parts/start-files.sh /tmp/w/
COPY build_files/parts /tmp/w/parts
RUN bash /tmp/w/85-drive-lock.sh && $MAKE && rm -rf /tmp/w
RUN printf '[[registry]]\nprefix = "ghcr.io/hazemanx/xora-locked"\nlocation = "10.0.2.2:5000/xora-locked"\ninsecure = true\n' > /etc/containers/registries.conf.d/99-test.conf; echo one > /usr/share/xora/lock-test
F
sudo podman build -q -t localhost/xora-locked -f /tmp/Lock . > "$OUT/build.txt" 2>&1 || { tail -40 "$OUT/build.txt"; bad "the image didn't build"; exit 1; }
sudo podman run --rm localhost/xora-locked bash -c 'lsinitrd /usr/lib/modules/*/initramfs.img | grep -E "xora-first-start|systemd-cryptsetup$"; ls -l /usr/lib/modules/*/initramfs.img'

# The disk, as the installer leaves it.
truncate -s 30G disk.raw
sgdisk -n1:0:+600M -t1:ef00 -n2:0:+2G -t2:8300 -n4:0:+1M -t4:ef02 -n3:0:0 -t3:8305 disk.raw > /dev/null; L="$(sudo losetup -Pf --show disk.raw)"; sleep 2
head -c 32 /dev/urandom | base64 -w0 | sudo tee /run/xora-drive-key > /dev/null
sudo cryptsetup -q luksFormat --type luks2 --pbkdf-memory 262144 --key-file /run/xora-drive-key "${L}p3"
LU="$(sudo cryptsetup luksUUID "${L}p3")"; sudo cryptsetup open --key-file /run/xora-drive-key "${L}p3" "luks-$LU"; P="/dev/mapper/luks-$LU"
sudo mkfs.vfat -F32 "${L}p1" > /dev/null; sudo mkfs.ext4 -q "${L}p2"; sudo mkfs.btrfs -q -f "$P"
sudo mkdir -p /mnt/x; sudo mount -o compress=zstd:1 "$P" /mnt/x; sudo mkdir /mnt/x/boot; sudo mount "${L}p2" /mnt/x/boot; sudo mkdir /mnt/x/boot/efi; sudo mount "${L}p1" /mnt/x/boot/efi
sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t -v /dev:/dev -v /run/udev:/run/udev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out" -v /mnt/x:/target localhost/xora-locked \
    bootc install to-filesystem --generic-image --target-imgref "$REF" --skip-fetch-check --root-ssh-authorized-keys /out/test/key.pub \
    --karg systemd.wants=sshd.service --karg systemd.mask=xora-first-boot-apps.timer --karg quiet --karg rhgb --karg "rd.luks.uuid=luks-$LU" /target > "$OUT/install.txt" 2>&1 || { tail -30 "$OUT/install.txt"; bad "the install failed"; exit 1; }
sudo mount -o remount,rw /mnt/x; sudo mount -o remount,rw /mnt/x/boot     # bootc leaves them read-only
V="$(sudo find /mnt/x/ostree/deploy -maxdepth 2 -name var -type d | head -1)"
sudo podman run --rm --privileged -v /dev:/dev -v /run/xora-drive-key:/run/xora-drive-key -v /mnt/x:/target localhost/xora-locked $H install "${L}p3" "/target$(dirname "${V#/mnt/x}")" /target/boot || { bad "drive-lock install"; exit 1; }
sudo cat /mnt/x/boot/loader/entries/*.conf | grep options
sudo umount -R /mnt/x; sudo cryptsetup close "luks-$LU"; sudo losetup -d "$L"; sudo chown "$(id -u)" disk.raw

tour() { python3 .github/scripts/vmctl.py "$1" "$OUT"; local r=$?; for f in "$OUT"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done; rm -f "$OUT/.look"; return $r; }
desktop() { vm 'loginctl list-sessions --no-legend | grep -E "^ *[0-9a-z]+ +1000 +[a-z]+ +seat0 .*user"' > /dev/null; }
say() { printf 'wait 1\ntype %s\nwait 1\nkey ret\n' "$1" > /tmp/say; tour /tmp/say; }
wallet() {    # can apps read the saved passwords without a question?
  vm 'U="runuser -u testperson -- env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus busctl --user"; ps -eo user:12,pid,cmd | grep -E "ksecretd|kwalletd" | grep -v grep; ls -la /home/testperson/.local/share/kwalletd; $U call org.kde.kwalletd6 /modules/kwalletd6 org.kde.KWallet isOpen s kdewallet; $U call org.kde.kwalletd6 /modules/kwalletd6 org.kde.KWallet wallets; $U call org.freedesktop.secrets /org/freedesktop/secrets org.freedesktop.Secret.Service ReadAlias s default; $U tree org.freedesktop.secrets; for c in $($U tree --list org.freedesktop.secrets | grep -E "collection/[^/]+$|aliases/default$"); do echo "$c $($U get-property org.freedesktop.secrets $c org.freedesktop.Secret.Collection Locked)"; done' 2>&1 | tee /tmp/wallet
  grep -qE "(collection|aliases)/.* b false" /tmp/wallet && ok "saved passwords are open too" || bad "saved passwords stayed closed"; }
state() { vm $H status; }
asks() {    # $1 name: the computer waits for a password instead of starting
  local i t=$SECONDS; sleep $((20 * SLOW))      # what's on the screen, read like a person would
  while (( SECONDS - t < 140 * SLOW )); do
    mon "screendump /tmp/s.ppm"; sleep 2; convert /tmp/s.ppm -crop 320x80+560+570 +repage -colorspace gray -level 8%,60% -resize 300% -negate /tmp/o.png
    tesseract /tmp/o.png - --psm 6 2> /dev/null | grep -q "your password" && { i=yes; break; }; sleep 5; done
  shot "$1"; [[ -n "${i:-}" ]] && ok "the screen asks for the password" || bad "nothing on the screen asks for the password"
  if vm true; then bad "it started without asking"; return 1; fi; ok "and waits for it"; }

echo "== 1. The very first start"
power_on; wait_up $((20 * SLOW)) && ok "opens by itself the first time" || { shot 1-stuck; bad "the first start never finished"; exit 1; }
vm 'cat /proc/cmdline; getenforce; lsblk -o NAME,FSTYPE,MOUNTPOINTS; ls -lZ /boot/xora-first-start.key /var/lib/xora/drive; systemd-analyze'; state
state | grep -q '"firstStart": true' && ok "waiting for the first password" || bad "state at first start"
echo "== 2. The welcome screens"
W=tests/iso/wizard.txt; (( SLOW > 1 )) && W=tests/iso/wizard-slow.txt; sleep 20
tour $W || bad "the welcome screens"
sleep $((30 * SLOW)); state; vm 'getent passwd 1000; ls /boot/*.key; journalctl -b --no-pager | grep -iE "avc.*(denied)|drive-lock|xorapass" | tail -20'
state | grep -q '"firstStart": false' && ok "the drive has the password from the welcome screens" || { shot 2-stuck; vm "ps axfo user:12,pid,etime,cmd | grep -v \"\\[\" | tail -40; journalctl -b --no-pager | grep -iE \"setup|locale|polkit|kauth|dbus|denied\" | grep -v bootupctl | tail -60"; bad "the drive never got the password"; exit 1; }
vm '! test -e /boot/xora-first-start.key' && ok "the one-time key is gone" || bad "the one-time key is still there"
echo "== 3. Every start after that"
B="$(boot_id)"; vm systemctl reboot; asks 3-asks || exit 1; { say wrong-one; sleep $((12 * SLOW)); shot 3-wrong; vm true && bad "a wrong password let it start" || ok "a wrong password doesn't open it"; }
for i in 2 3 4; do say "wrong-$i"; sleep $((12 * SLOW)); done; shot 3-forgot
say xora-test-1; wait_new_boot "$B" $((40 * SLOW)) && ok "the sign-in password opens it" || { shot 3-stuck; bad "the right password didn't start it"; exit 1; }
vm systemd-analyze; sleep $((40 * SLOW)); shot 3-desktop; wallet; desktop && ok "straight to the desktop, without asking again" || bad "asked for the password a second time"
vm 'journalctl -b -t xora-drive --no-pager; ls -lZ /run/xora-sign-in; journalctl -b --no-pager | grep -iE "avc.*denied|loadkey|autologin|kwallet" | grep -v bootupctl | tail -20'
echo "== 4. Password changed in Settings, caught at the sign-in screen"
U="$(vm 'id -nu 1000')"; vm "usermod -p '$(openssl passwd -6 changed-one-2)' $U"; state
B="$(boot_id)"; vm systemctl reboot; asks 4-asks || exit 1; say xora-test-1; wait_new_boot "$B" $((40 * SLOW)) || { shot 4-stuck; bad "the old password didn't open the drive"; exit 1; }
sleep $((40 * SLOW)); desktop && bad "the old password signed them in" || ok "the old password opens the drive, but doesn't sign in"
sleep $((20 * SLOW)); shot 4-sign-in; say changed-one-2; sleep $((25 * SLOW)); shot 4-signed-in
state | grep -q '"behind": \[\]' && ok "the drive caught up at sign-in" || bad "the drive didn't catch up"
vm 'loginctl list-sessions --no-legend; journalctl -b --no-pager | grep -iE "avc.*denied|SELINUX_ERR|drive-lock|xora-drive|pam_exec|plasmalogin.*pam" | grep -vE "bootupctl|rlimitinh|siginh|noatsecure" | tail -60'
vm "su - $U -c 'true'; printf 'In-Terminal-77\\nIn-Terminal-77\\n' | runcon -t passwd_t passwd --stdin $U"; vm "printf %s In-Terminal-77 | cryptsetup open --test-passphrase --key-file - /dev/disk/by-uuid/\$(cryptsetup luksUUID /dev/vda3)" && ok "a change in Terminal reaches the drive" || bad "a change in Terminal never reached the drive"
vm "echo '$U:changed-one-2' | xorapass"; sleep 8
echo "-- saved passwords, signed in the usual way"; wallet; vm "ls -l /var/lib/xora/drive; journalctl -b -t xora-drive --no-pager | grep -i saved"
grep -qw quick tests/drive/chips && exit $BAD
echo "== 5. The recovery key"
K="$(vm "$H newkey" | python3 -c 'import json,sys;print(json.load(sys.stdin)["key"])')"; printf '%s\n%s\n' "$K" "${K: -9}" | vm "$H recovery"
B="$(boot_id)"; vm systemctl reboot; asks 5-asks || exit 1; sleep 200; say "$K"; wait_new_boot "$B" $((40 * SLOW)) && ok "the recovery key opens it" || { shot 5-stuck; bad "the recovery key didn't open it"; exit 1; }
sleep $((40 * SLOW)); desktop && bad "the recovery key signed someone in" || ok "after the recovery key, the sign-in screen still asks"
B="$(boot_id)"; vm systemctl reboot; asks 6-asks || exit 1; say changed-one-2; wait_new_boot "$B" $((40 * SLOW)) && ok "the changed password opens it" || { shot 6-stuck; bad "the changed password didn't open it"; }
sleep $((40 * SLOW)); shot 6-desktop; desktop && { ok "and signs in with it"; wallet; } || bad "the changed password didn't sign in"
echo "== 6. An update, and going back"
printf 'FROM localhost/xora-locked\nLABEL org.opencontainers.image.version="two"\nCOPY build_files/parts/start-files.sh /tmp/w/\nRUN echo two > /usr/share/xora/lock-test; bash /tmp/w/start-files.sh && rm -rf /tmp/w\n' > /tmp/Two
sudo podman build -q -t localhost/xora-locked-two -f /tmp/Two . >> "$OUT/build.txt" 2>&1 && publish localhost/xora-locked-two || bad "the update didn't build"
running() { [[ "$(vm cat /usr/share/xora/lock-test)" == "$1" ]]; }
vm 'systemctl start xora-update.service; cat /run/xora-update.json; bootc status | head -20'
B="$(boot_id)"; vm systemctl reboot; asks 7-asks || exit 1; say changed-one-2; wait_new_boot "$B" $((40 * SLOW)) || { shot 7-stuck; bad "the update didn't start"; exit 1; }
running two && ok "the same password opens it after an update" || bad "the update isn't running"; sleep $((40 * SLOW)); desktop && ok "and signs in" || { bad "no sign-in after the update"; shot 7-no-sign-in; vm 'systemctl status xora-sign-in plasmalogin --no-pager | cat; systemd-analyze; systemctl list-jobs --no-pager; journalctl -b --no-pager -o short-monotonic | grep -E "xora|plasmalogin|cryptsetup|avc" | cut -c1-200 | tail -70'; }; state
vm '/usr/libexec/xora/update-root rollback'
B="$(boot_id)"; vm systemctl reboot; asks 8-asks || exit 1; say changed-one-2; wait_new_boot "$B" $((40 * SLOW)) || { shot 8-stuck; bad "going back didn't start"; exit 1; }
running one && ok "and after going back" || bad "going back didn't happen"; sleep $((40 * SLOW)); desktop && ok "and signs in" || bad "no sign-in after going back"
exit $BAD
