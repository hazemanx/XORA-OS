#!/bin/bash
# The first start of an installed ARM XORA (the setup screens), on its own: no
# installer, then an account and signing in. It takes minutes instead of hours. Emulated.   arm-first.sh OUT
set -x; OUT="$1"; mkdir -p "$OUT" test; IMG=ghcr.io/hazemanx/xora-os-arm:preview
sudo podman pull -q "$IMG"; ssh-keygen -q -t ed25519 -N "" -f test/key; truncate -s 24G disk.raw
sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out" "$IMG" \
  bootc install to-disk --via-loopback --filesystem btrfs --wipe --generic-image --root-ssh-authorized-keys /out/test/key.pub --karg systemd.wants=sshd.service --karg systemd.default_device_timeout_sec=900 --karg console=tty0 --karg console=ttyAMA0 /out/disk.raw > "$OUT/install.txt" 2>&1 || { tail "$OUT/install.txt"; exit 1; }
sudo chown "$(id -u)" disk.raw; cp /usr/share/AAVMF/AAVMF_VARS.fd vars.fd
qemu-system-aarch64 -machine virt -accel tcg,thread=multi -cpu max,pauth-impdef=on -smp 4 -m 8192 -drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd -drive if=pflash,format=raw,file=vars.fd \
  -drive file=disk.raw,format=raw,if=virtio,cache=unsafe -device virtio-gpu-pci,xres=1440,yres=900 -device qemu-xhci -device usb-tablet -device usb-kbd \
  -nic user,model=virtio-net-pci,hostfwd=tcp::2222-:22 -monitor unix:/tmp/mon.sock,server,nowait -qmp unix:/tmp/qmp.sock,server,nowait -display none -serial "file:$OUT/serial.log" -daemonize || exit 1
shot() { echo "screendump /tmp/s.ppm" | socat -t 5 - UNIX-CONNECT:/tmp/mon.sock > /dev/null; sleep 3; convert /tmp/s.ppm "$OUT/$1.png"; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=30 root@localhost "$@"; }
for _ in $(seq 60); do vm true && break; sleep 10; done
set +x
state() { uptime; vm 'uptime; systemctl list-jobs --no-pager | head -5; loginctl --no-legend; ps -eo pid,etimes,time,user,args | grep -E "plasma|kwin|login" | grep -v grep | cut -c1-150'; }
drive() { local r=0; python3 .github/scripts/vmctl.py "$1" "$OUT" || r=1; rm -f "$OUT/.look"; for f in "$OUT"/*.ppm; do [[ -e "$f" ]] && convert "$f" "${f%.ppm}.png" && rm -f "$f"; done; return $r; }
signed() { vm 'loginctl list-sessions --no-legend | grep -E "^ *[0-9a-z]+ +1000 +[a-z]+ +seat0 .*user"' > /dev/null; }
for _ in $(seq 60); do vm 'pgrep -f plasma-setup > /dev/null && loginctl --no-legend | grep -q seat0' && break; sleep 10; done; state
drive tests/iso/wizard-slow.txt || { shot 8z-stuck; echo "FAIL  stuck in the setup screens"; }; state; echo "account: $(vm "getent passwd 1000")"
for i in 1 2 3 4; do signed && break; drive tests/iso/sign-in-slow.txt; cp "$OUT/8i-sign-in.png" "$OUT/8i-sign-in-$i.png"; done
if signed; then echo "ok    signed in"; else echo "FAIL  not signed in"; fi
drive tests/iso/desktop-slow.txt && echo "ok    the desktop is up" || { shot 9z-stuck; echo "FAIL  no desktop to see"; }; state
vm 'free -m; ps -eo user,args | grep -c "^[^ ]* */usr/bin/plasmashell"'
vm 'systemctl get-default; ls -l /etc/systemd/system/default.target; journalctl -b --no-pager -u plasma-setup -u plasmalogin -u user@.service | tail -60; journalctl -b --no-pager | grep -iE "plasma|kwin|timed out|coredump|segfault|selinux|avc" | tail -120; coredumpctl --no-pager list | tail' > "$OUT/journal.txt" 2>&1
vm 'poweroff'; exit 0
