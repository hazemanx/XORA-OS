#!/bin/bash
# A locked XORA computer, from its very first start: opens by itself once, takes
# the password made in the welcome screens, then asks for it at every start.
#   start.sh OUTDIR IMAGE
set -uo pipefail
mkdir -p "$1"; OUT="$(realpath "$1")"; BASE="$2"
sed "s/-device virtio-gpu-pci,xres/-device $([[ $(uname -m) == aarch64 ]] && echo virtio-gpu-pci || echo virtio-vga),xres/" tests/steady/vm.sh > /tmp/vm.sh; . /tmp/vm.sh
SLOW=1; [[ $A == aarch64 ]] && SLOW=8
H=/usr/libexec/xora/drive-lock
cat > /tmp/Lock <<F
FROM $BASE
COPY system_files/usr /usr
COPY build_files/85-drive-lock.sh build_files/parts/start-files.sh /tmp/w/
COPY build_files/parts /tmp/w/parts
RUN bash /tmp/w/85-drive-lock.sh && bash /tmp/w/start-files.sh && rm -rf /tmp/w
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
    bootc install to-filesystem --generic-image --skip-fetch-check --root-ssh-authorized-keys /out/test/key.pub \
    --karg systemd.wants=sshd.service --karg systemd.mask=xora-first-boot-apps.timer --karg quiet --karg rhgb --karg "rd.luks.uuid=luks-$LU" /target > "$OUT/install.txt" 2>&1 || { tail -30 "$OUT/install.txt"; bad "the install failed"; exit 1; }
sudo mount -o remount,rw /mnt/x; sudo mount -o remount,rw /mnt/x/boot     # bootc leaves them read-only
V="$(sudo find /mnt/x/ostree/deploy -maxdepth 2 -name var -type d | head -1)"
sudo podman run --rm --privileged -v /dev:/dev -v /run/xora-drive-key:/run/xora-drive-key -v /mnt/x:/target localhost/xora-locked $H install "${L}p3" "/target$(dirname "${V#/mnt/x}")" /target/boot || { bad "drive-lock install"; exit 1; }
sudo cat /mnt/x/boot/loader/entries/*.conf | grep options
sudo umount -R /mnt/x; sudo cryptsetup close "luks-$LU"; sudo losetup -d "$L"; sudo chown "$(id -u)" disk.raw

tour() { python3 .github/scripts/vmctl.py "$1" "$OUT"; local r=$?; for f in "$OUT"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done; rm -f "$OUT/.look"; return $r; }
say() { printf 'wait 1\ntype %s\nwait 1\nkey ret\n' "$1" > /tmp/say; tour /tmp/say; }
state() { vm $H status; }
asks() {    # $1 name: the computer waits for a password instead of starting
  sleep $((35 * SLOW)); shot "$1"; if vm true; then bad "it started without asking"; return 1; fi; ok "asks for the password at start-up"; }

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
say xora-test-1; wait_new_boot "$B" $((40 * SLOW)) && ok "the sign-in password opens it" || { shot 3-stuck; bad "the right password didn't start it"; exit 1; }
vm systemd-analyze
echo "== 4. Password changed in Settings, caught at the sign-in screen"
U="$(vm 'id -nu 1000')"; vm "usermod -p '$(openssl passwd -6 changed-one-2)' $U"; state
vm 'ls -Z '$H'; getenforce; systemctl show plasmalogin -p NoNewPrivileges,ProtectSystem,ProtectHome,PrivateDevices,PrivateTmp,RestrictSUIDSGID,ReadOnlyPaths,DevicePolicy; for p in $(pgrep -f plasmalogin); do echo "$(tr "\0" " " < /proc/$p/cmdline | cut -c1-90) $(cat /proc/$p/attr/current | tr -d "\0") $(grep NoNewPrivs /proc/$p/status) uid $(awk "/^Uid/{print \$2,\$3}" /proc/$p/status)"; done; semodule -DB'; vm 'cat > /root/wrap; mkdir -p /root/real; cp '$H' /root/real/drive-lock; chmod 755 /root/wrap; chcon -t xora_drive_exec_t /root/wrap; mount --bind /root/wrap '$H'; ls -Z '$H <<'W'
#!/usr/bin/python3
# For this test only: what the sign-in screen hands over (sizes, never the password).
import os, subprocess, sys, syslog
b = sys.stdin.buffer.read(4096); g = lambda f: open(f).read().strip("\0\n ")
syslog.openlog("xora-drive")
try: here = os.listdir("/var/lib/xora/drive")
except OSError as e: here = repr(e)
syslog.syslog(f"called {sys.argv[1:]} user={os.environ.get('PAM_USER')} service={os.environ.get('PAM_SERVICE')} uid={os.getuid()},{os.geteuid()} domain={g('/proc/self/attr/current')} got={len(b)} sees={here}")
r = subprocess.run(["/usr/bin/python3", "/root/real/drive-lock", *sys.argv[1:]], input=b, capture_output=True)
syslog.syslog(f"ended {r.returncode} {r.stdout[-300:]} {r.stderr[-600:]}"); sys.exit(r.returncode)
W
 sleep $((20 * SLOW)); shot 4-sign-in; say changed-one-2; sleep $((25 * SLOW)); shot 4-signed-in
state | grep -q '"behind": \[\]' && ok "the drive caught up at sign-in" || bad "the drive didn't catch up"
vm 'loginctl list-sessions --no-legend; journalctl -b --no-pager | grep -iE "avc.*denied|SELINUX_ERR|drive-lock|xora-drive|pam_exec|plasmalogin.*pam" | grep -vE "bootupctl|rlimitinh|siginh|noatsecure" | tail -60; semodule -B'
vm 'cat > /root/signin.py' < tests/drive/signin.py
vm "runcon system_u:system_r:xdm_t:s0-s0:c0.c1023 python3 /root/signin.py plasmalogin $U changed-one-2; sleep 3; journalctl -t xora-drive --no-pager | tail; ls -lZ /etc/pam.d/postlogin /etc/authselect/postlogin; tail -3 /etc/authselect/postlogin; cat /usr/lib/pam.d/plasmalogin /etc/pam.d/plasmalogin 2>/dev/null | head -12; umount $H"
vm "su - $U -c 'true'; printf 'In-Terminal-77\\nIn-Terminal-77\\n' | runcon -t passwd_t passwd --stdin $U"; vm "printf %s In-Terminal-77 | cryptsetup open --test-passphrase --key-file - /dev/disk/by-uuid/\$(cryptsetup luksUUID /dev/vda3)" && ok "a change in Terminal reaches the drive" || bad "a change in Terminal never reached the drive"
vm "echo '$U:changed-one-2' | xorapass"; sleep 8
echo "== 5. The recovery key"
K="$(vm "$H newkey" | python3 -c 'import json,sys;print(json.load(sys.stdin)["key"])')"; printf '%s\n%s\n' "$K" "${K: -9}" | vm "$H recovery"
B="$(boot_id)"; vm systemctl reboot; asks 5-asks || exit 1; say "$K"; wait_new_boot "$B" $((40 * SLOW)) && ok "the recovery key opens it" || { shot 5-stuck; bad "the recovery key didn't open it"; exit 1; }
B="$(boot_id)"; vm systemctl reboot; asks 6-asks || exit 1; say changed-one-2; wait_new_boot "$B" $((40 * SLOW)) && ok "the changed password opens it" || { shot 6-stuck; bad "the changed password didn't open it"; }
exit $BAD
