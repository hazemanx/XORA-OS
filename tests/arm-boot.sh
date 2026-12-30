#!/bin/bash
# Installs the ARM image to a throwaway disk, starts it in a virtual ARM
# computer, signs in and takes screenshots. GitHub's ARM machines may not offer
# hardware virtualization; then it runs emulated: slow, so its timings mean nothing.
set -x
IMG=localhost/xora-os-radxa
sudo apt-get update -q && sudo apt-get install -yq qemu-system-arm qemu-efi-aarch64 qemu-utils socat imagemagick
mkdir -p test shots; ssh-keygen -q -t ed25519 -N "" -f test/key
truncate -s 24G disk.raw
BOOTC=(sudo podman run --rm --privileged --pid=host --security-opt label=type:unconfined_t
    -v /dev:/dev -v /var/lib/containers:/var/lib/containers -v "$PWD:/out")
# Installed copies ask here for updates (see .github/workflows/arm.yml).
OPTS=(--generic-image --target-imgref ghcr.io/hazemanx/xora-os-arm:preview --root-ssh-authorized-keys /out/test/key.pub
    --karg systemd.wants=sshd.service --karg systemd.mask=xora-first-boot-apps.timer
    --karg systemd.mask=flatpak-system-update.timer --karg systemd.default_device_timeout_sec=900 --karg console=tty0 --karg console=ttyAMA0)
# The system disk is compressed as it's written (btrfs zstd, light setting).
compressed() {
    sudo apt-get install -yq gdisk btrfs-progs dosfstools &&
    sgdisk -n1:0:+600M -t1:ef00 -n2:0:+1G -t2:8300 -n3:0:0 -t3:8305 disk.raw &&
    LOOP="$(sudo losetup -Pf --show disk.raw)" && sleep 2 &&
    sudo mkfs.vfat -F32 "${LOOP}p1" && sudo mkfs.ext4 -q "${LOOP}p2" && sudo mkfs.btrfs -q -f "${LOOP}p3" &&
    sudo mkdir -p /mnt/x && sudo mount -o compress=zstd:1 "${LOOP}p3" /mnt/x &&
    sudo mkdir /mnt/x/boot && sudo mount "${LOOP}p2" /mnt/x/boot &&
    sudo mkdir /mnt/x/boot/efi && sudo mount "${LOOP}p1" /mnt/x/boot/efi &&
    "${BOOTC[@]}" -v /mnt/x:/target "$IMG" bootc install to-filesystem --skip-fetch-check \
        "${OPTS[@]}" --karg rootflags=compress=zstd:1 /target
    local ok=$?
    df -m /mnt/x | tail -1; sudo umount -R /mnt/x; sudo losetup -d "$LOOP"; return $ok
}
if compressed; then echo "disk: compressed" | tee shots/result.txt
else
    echo "disk: plain (compressed install failed)" | tee shots/result.txt
    "${BOOTC[@]}" "$IMG" bootc install to-disk --via-loopback --filesystem btrfs --wipe "${OPTS[@]}" /out/disk.raw || exit 1
fi
echo "download size, compressed (MB): $(sudo zstd -3 -T0 -c disk.raw | wc -c | awk '{print int($1/1e6)}')" | tee -a shots/result.txt
sudo chown "$(id -u)" disk.raw
sudo chmod 666 /dev/kvm 2> /dev/null
if [[ -w /dev/kvm ]]; then ACC=(-accel kvm -cpu host); else ACC=(-accel tcg,thread=multi -cpu max,pauth-impdef=on); fi
echo "acceleration: ${ACC[*]}" | tee -a shots/result.txt
cp /usr/share/AAVMF/AAVMF_VARS.fd vars.fd
qemu-system-aarch64 -machine virt "${ACC[@]}" -smp 4 -m 4096 \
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
vm 'useradd -m -G wheel xora; echo xora:xora | chpasswd; touch /etc/plasma-setup-done; systemctl disable --now plasma-setup.service
    kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Daemon --key Autolock false
    # Keep the screen awake and bright, or the pictures come out dim or black.
    for k in DimDisplayWhenIdle TurnOffDisplayWhenIdle; do
        kwriteconfig6 --file /etc/xdg/powerdevilrc --group AC --group Display --key $k false; done
    kwriteconfig6 --file /etc/xdg/powerdevilrc --group AC --group SuspendAndShutdown --key AutoSuspendAction 0
    timedatectl set-timezone America/New_York
    printf "[Autologin]\nUser=xora\nSession=plasma\n" >> /etc/plasmalogin.conf; systemctl restart plasmalogin'
for _ in $(seq 40); do vm 'pgrep -u xora plasmashell' && break; sleep 15; done
sleep 600; shot 2-desktop
vm 'echo "machine: $(uname -mr)"; . /etc/os-release; echo "base: $PRETTY_NAME"
    pgrep -u xora -a plasmashell; pgrep -u xora -a kwin_wayland | head -1
    echo "failed services:"; systemctl --failed --no-legend --plain; journalctl -b -u bootloader-update --no-pager | tail -6; free -m; swapon --show
    du -sm /var/lib/flatpak /var/log 2> /dev/null
    echo "system disk (MB used):"; df -m /sysroot /boot /boot/efi | awk "{print \$3,\$6}"
    ps -eo rss,comm --sort=-rss | head -12
    echo "imsg: $(/usr/lib/xora/bin/imsg --version 2>&1)"; ancs-client --version
    uxplay -h 2>&1 | head -1; ldd /usr/libexec/xora/xora-quicklook | grep "not found"
    journalctl -b --no-pager | grep -iE "org.xora|plasmashell.*error" | tail -15' | tee -a shots/result.txt
# Opens an app inside the signed-in user's own session (as the PC test does),
# then notes whether it's really running, and what it said if not.
as_user() {
    vm "systemd-run --user -M xora@ --collect --unit=test-$(basename $1) $*" 2>&1 | tee -a shots/result.txt
    sleep 45
    if vm "pgrep -u xora -f $1" > /dev/null; then echo "APP $1: running" | tee -a shots/result.txt
    else echo "APP $1: NOT running" | tee -a shots/result.txt; vm "journalctl -b --no-pager _UID=\$(id -u xora) | grep -vE '^ +#|Stack trace|Module ' | tail -40; systemctl --user -M xora@ show-environment | grep -E 'DISPLAY|QT_'; ls /run/user/\$(id -u xora) | grep wayland" | tee -a shots/result.txt; fi
}
key() { echo "sendkey $1" | socat -t 5 - UNIX-CONNECT:/tmp/mon.sock > /dev/null; }
as_user dolphin; sleep 120; shot 3-files; vm 'pkill dolphin'; sleep 10
as_user systemsettings; sleep 150; shot 4-settings; vm 'pkill systemsettings'; sleep 10
as_user firefox about:blank; sleep 150; shot 5-browser; vm 'pkill firefox'; sleep 10
key meta_l; sleep 60; shot 6-apps; key esc
as_user /usr/libexec/xora/xora-hub update; sleep 90; shot 7-software-update; vm 'pkill xora-hub'; sleep 5
as_user /usr/libexec/xora/xora-hub backups; sleep 60; shot 8-backups; vm 'pkill xora-hub'; sleep 5
as_user /usr/libexec/xora/xora-hub nearby; sleep 60; shot 9-nearby
vm 'echo "nearby: $(systemd-run --user -M xora@ --quiet --wait --pipe --collect /usr/libexec/xora/nearby status | cut -c1-300)"; pkill xora-hub' | tee -a shots/result.txt
key meta_l-n; sleep 60; shot 10-notification-center; key esc
vm 'echo "scrcpy: $(/usr/lib/xora/scrcpy/scrcpy --version 2>&1 | head -1)"; adb --version | head -1
    echo "iphone: $(runuser -u xora -- /usr/libexec/xora/iphone-cable status)"
    echo "update: $(runuser -u xora -- /usr/libexec/xora/update status)"
    # The backup engine, natively on ARM: save, change, bring back.
    cd /tmp; mkdir -p bk/src; echo first > bk/src/a; R="restic --insecure-no-password -r /tmp/bk/repo"
    $R init > /dev/null && $R backup bk/src > /dev/null; echo second > bk/src/a; $R restore latest --target bk/out > /dev/null
    echo "backup brings back: $(find bk/out -name a -exec cat {} +)"' | tee -a shots/result.txt
# System only; the apps installed on first start (Office, Mail, Nearby Share)
# are counted apart, as on the PC. Over the ceiling, the build fails.
USED="$(vm "df -m /sysroot /boot | awk 'NR>1{s+=\$3} END{print s}'")"; LIMIT=4700
echo "system total: ${USED} MB (ceiling ${LIMIT})" | tee -a shots/result.txt
[[ "${USED}" -le "${LIMIT}" ]] || { echo "over the ceiling"; exit 1; }
vm 'pgrep -u xora plasmashell' > /dev/null || { echo "desktop not running" | tee -a shots/result.txt; exit 1; }
