#!/bin/bash
# The first start of an installed ARM XORA (the setup screens), on its own: no
# installer, so it takes minutes instead of hours. Emulated.   arm-first.sh OUT
set -x; OUT="$1"; mkdir -p "$OUT" test; IMG=ghcr.io/hazemanx/xora-os-arm:preview
sudo podman pull -q "$IMG"; ssh-keygen -q -t ed25519 -N "" -f test/key; truncate -s 24G disk.raw
sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out" "$IMG" \
  bootc install to-disk --via-loopback --filesystem btrfs --wipe --generic-image --root-ssh-authorized-keys /out/test/key.pub --karg systemd.wants=sshd.service --karg console=tty0 --karg console=ttyAMA0 /out/disk.raw > "$OUT/install.txt" 2>&1 || { tail "$OUT/install.txt"; exit 1; }
sudo chown "$(id -u)" disk.raw; cp /usr/share/AAVMF/AAVMF_VARS.fd vars.fd
qemu-system-aarch64 -machine virt -accel tcg,thread=multi -cpu max,pauth-impdef=on -smp 4 -m 8192 -drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd -drive if=pflash,format=raw,file=vars.fd \
  -drive file=disk.raw,format=raw,if=virtio,cache=unsafe -device virtio-gpu-pci,xres=1440,yres=900 -device qemu-xhci -device usb-tablet -device usb-kbd \
  -nic user,model=virtio-net-pci,hostfwd=tcp::2222-:22 -monitor unix:/tmp/mon.sock,server,nowait -display none -serial "file:$OUT/serial.log" -daemonize || exit 1
shot() { echo "screendump /tmp/s.ppm" | socat -t 5 - UNIX-CONNECT:/tmp/mon.sock > /dev/null; sleep 3; convert /tmp/s.ppm "$OUT/$1.png"; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=30 root@localhost "$@"; }
for _ in $(seq 60); do vm true && break; sleep 10; done
set +x
for m in 0 1 2 4 6 9 12 16; do
  while (( SECONDS < ${T0:=$SECONDS} + m * 60 )); do sleep 2; done
  shot "$m-min"; echo "== $m min"; vm 'uptime; systemctl list-jobs --no-pager | head; for u in plasma-setup plasmalogin getty@tty1; do echo "$u $(systemctl is-active $u) $(systemctl show -p Result,NRestarts,ExecMainStatus --value $u | xargs)"; done; loginctl --no-legend; ps -eo pid,etimes,time,user,args | grep -E "plasma|kwin|login" | grep -v grep | cut -c1-150'
done
vm 'systemctl get-default; ls -l /etc/systemd/system/default.target; journalctl -b --no-pager -u plasma-setup -u plasmalogin -u user@.service | tail -60; journalctl -b --no-pager | grep -iE "plasma|kwin|drm|timed out|coredump|segfault|selinux|avc" | tail -120; coredumpctl --no-pager list | tail' > "$OUT/journal.txt" 2>&1
vm 'poweroff'; exit 0
