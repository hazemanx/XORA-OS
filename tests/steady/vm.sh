# Installs a XORA image on a throwaway disk and starts it. Sourced.
#   start_disk IMAGE   then vm CMD, shot NAME, mon CMD, wait_up, wait_down
A=$(uname -m); mkdir -p "$OUT" test; [[ -f test/key ]] || ssh-keygen -q -t ed25519 -N "" -f test/key
make_disk() {
  truncate -s 24G disk.raw
  sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out" "$1" \
    bootc install to-disk --via-loopback --filesystem btrfs --wipe --generic-image ${REF:+--target-imgref "$REF"} --skip-fetch-check --root-ssh-authorized-keys /out/test/key.pub \
    --karg systemd.wants=sshd.service --karg systemd.mask=xora-first-boot-apps.timer --karg console=tty0 --karg "console=$([[ $A == aarch64 ]] && echo ttyAMA0 || echo ttyS0)" /out/disk.raw > "$OUT/install.txt" 2>&1 || { tail -30 "$OUT/install.txt"; exit 1; }
  sudo chown "$(id -u)" disk.raw
}
power_on() {
  local fw; sudo chmod 666 /dev/kvm 2> /dev/null
  if [[ $A == aarch64 ]]; then fw=/usr/share/AAVMF/AAVMF; [[ -f vars.fd ]] || cp ${fw}_VARS.fd vars.fd
    set -- qemu-system-aarch64 -machine virt -accel tcg,thread=multi -cpu max,pauth-impdef=on -drive if=pflash,format=raw,readonly=on,file=${fw}_CODE.fd
  else fw=/usr/share/OVMF/OVMF; [[ -f vars.fd ]] || cp ${fw}_VARS_4M.fd vars.fd
    set -- qemu-system-x86_64 -machine q35 -enable-kvm -cpu host -drive if=pflash,format=raw,readonly=on,file=${fw}_CODE_4M.fd; fi
  "$@" -smp 4 -m 6144 -drive if=pflash,format=raw,file=vars.fd -drive file=disk.raw,format=raw,if=virtio,cache=unsafe \
    -device virtio-gpu-pci,xres=1440,yres=900 -device qemu-xhci -device usb-tablet -device usb-kbd -device "$([[ $A == aarch64 ]] && echo i6300esb || echo i6300esb)" -action watchdog=reset \
    -nic user,model=virtio-net-pci,hostfwd=tcp::2222-:22 -monitor unix:/tmp/mon.sock,server,nowait -display none -serial "file:$OUT/serial.log" -daemonize
}
mon() { echo "$*" | socat -t 5 - UNIX-CONNECT:/tmp/mon.sock > /dev/null; }
shot() { mon "screendump /tmp/s.ppm"; sleep 2; convert /tmp/s.ppm "$OUT/$1.png"; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=5 -o ServerAliveCountMax=4 -o ConnectTimeout=15 root@localhost "$@"; }
boot_id() { vm cat /proc/sys/kernel/random/boot_id; }
wait_up() { local i; for i in $(seq "${1:-120}"); do vm true && return 0; sleep 5; done; return 1; }          # tries, 5 s apart
wait_new_boot() { local i b; for i in $(seq "${2:-120}"); do b="$(boot_id)"; [[ -n "$b" && "$b" != "$1" ]] && return 0; sleep 5; done; return 1; }
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
