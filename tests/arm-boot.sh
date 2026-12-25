#!/bin/bash
# Installs the ARM image to a throwaway disk, starts it in a virtual ARM
# computer, signs in and takes screenshots. GitHub's ARM machines may not offer
# hardware virtualization; then it runs emulated: slow, so its timings mean nothing.
set -x
IMG=localhost/xora-os-radxa
sudo apt-get update -q && sudo apt-get install -yq qemu-system-arm qemu-efi-aarch64 qemu-utils socat imagemagick
mkdir -p test shots; ssh-keygen -q -t ed25519 -N "" -f test/key
truncate -s 24G disk.raw
sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t \
    -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out" "$IMG" \
    bootc install to-disk --generic-image --via-loopback --filesystem btrfs --wipe \
    --root-ssh-authorized-keys /out/test/key.pub \
    --karg systemd.wants=sshd.service --karg console=tty0 --karg console=ttyAMA0 /out/disk.raw || exit 1
sudo chown "$(id -u)" disk.raw
sudo chmod 666 /dev/kvm 2> /dev/null
if [[ -w /dev/kvm ]]; then ACC=(-accel kvm -cpu host); else ACC=(-accel tcg,thread=multi -cpu max,pauth-impdef=on); fi
echo "acceleration: ${ACC[*]}" | tee shots/result.txt
cp /usr/share/AAVMF/AAVMF_VARS.fd vars.fd
qemu-system-aarch64 -machine virt "${ACC[@]}" -smp 4 -m 6144 \
    -drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd \
    -drive if=pflash,format=raw,file=vars.fd \
    -drive file=disk.raw,format=raw,if=virtio,cache=unsafe \
    -device virtio-gpu-pci,xres=1440,yres=900 -device qemu-xhci -device usb-tablet -device usb-kbd \
    -nic user,model=virtio-net-pci,hostfwd=tcp::2222-:22 \
    -monitor unix:/tmp/mon.sock,server,nowait -display none -serial file:shots/serial.log -daemonize || exit 1
shot() { echo "screendump /tmp/s.ppm" | socat -t 5 - UNIX-CONNECT:/tmp/mon.sock > /dev/null; sleep 3; convert /tmp/s.ppm "shots/$1.png"; }
vm() { ssh -q -i test/key -p 2222 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=20 root@localhost "$@"; }
up=0; for _ in $(seq 60); do vm true && { up=1; break; }; sleep 20; done
shot 1-first-boot
[[ $up == 1 ]] || { echo "never answered" | tee -a shots/result.txt; tail -60 shots/serial.log; exit 1; }
vm 'useradd -m -G wheel xora; echo xora:xora | chpasswd; touch /etc/plasma-setup-done; systemctl disable plasma-setup.service
    printf "[Autologin]\nUser=xora\nSession=plasma\n" >> /etc/plasmalogin.conf; systemctl restart plasmalogin'
for _ in $(seq 40); do vm 'pgrep -u xora plasmashell' && break; sleep 15; done
sleep 240; shot 2-desktop
vm 'echo "machine: $(uname -mr)"; . /etc/os-release; echo "base: $PRETTY_NAME"
    pgrep -u xora -a plasmashell; pgrep -u xora -a kwin_wayland | head -1
    echo "failed services:"; systemctl --failed --no-legend --plain; free -m
    echo "imsg: $(/usr/lib/xora/bin/imsg --version 2>&1)"; ancs-client --version
    uxplay -h 2>&1 | head -1; ldd /usr/libexec/xora/xora-quicklook | grep "not found"
    journalctl -b --no-pager | grep -iE "org.xora|plasmashell.*error" | tail -15' | tee -a shots/result.txt
vm 'systemd-run -q --uid=xora --setenv=XDG_RUNTIME_DIR=/run/user/$(id -u xora) --setenv=WAYLAND_DISPLAY=wayland-0 --setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u xora)/bus --setenv=QT_QPA_PLATFORM=wayland dolphin'
sleep 120; shot 3-files
vm 'pgrep -u xora plasmashell' > /dev/null || { echo "desktop not running" | tee -a shots/result.txt; exit 1; }
