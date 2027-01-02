#!/usr/bin/bash
# Turns a XORA image into the live system on the USB stick. The approach (a
# live system built with Titanoboa, with the image to install carried inside)
# follows Bazzite's installer/ (Apache-2.0, github.com/ublue-os/bazzite).
set -euxo pipefail
: "${PAYLOAD:?}" "${TRACK:?}"

mkdir -p "$(realpath /root)" /var/lib/rpm-state
case "$(uname -m)" in
    x86_64)  CD=grub2-efi-x64-cdboot; GCD=gcdx64.efi; GRUB=grubx64.efi; BOOT=BOOTX64.EFI ;;
    aarch64) CD=grub2-efi-aa64-cdboot; GCD=gcdaa64.efi; GRUB=grubaa64.efi; BOOT=BOOTAA64.EFI ;;
esac

# The copy to install. Files it shares with the live system are stored once
# on the ISO, so this costs far less than its size.
podman pull "${PAYLOAD}"
podman tag "${PAYLOAD}" "${TRACK}"
podman images

# Booting from a stick, the signed-in "try it" session, and the installer.
dnf5 -y install dracut-live livesys-scripts anaconda-live firefox \
    libblockdev-btrfs libblockdev-crypto libblockdev-lvm libblockdev-dm \
    "${CD}" qemu-guest-agent
kernel="$(find /usr/lib/modules -mindepth 1 -maxdepth 1 -type d -printf '%f\n')"
test "$(wc -l <<< "${kernel}")" = 1
DRACUT_NO_XATTR=1 dracut --force --zstd --reproducible --no-hostonly \
    --add "dmsquash-live dmsquash-live-autooverlay" \
    "/usr/lib/modules/${kernel}/initramfs.img" "${kernel}"
sed -i 's/^livesys_session=.*/livesys_session=kde/' /etc/sysconfig/livesys
grep -qx livesys_session=kde /etc/sysconfig/livesys
systemctl enable livesys.service livesys-late.service
# Straight to the desktop. (livesys edits Fedora's own sign-in file for this;
# XORA has its own, so say it here.)
printf '\n[Autologin]\nUser=liveuser\nSession=plasma\nRelogin=true\n' >> /etc/plasmalogin.conf
cat /etc/plasmalogin.conf
touch /etc/plasma-setup-done        # no "create your account" on the stick

cp -rv /src/files/. /
chmod 0755 /usr/libexec/xora/live-* /usr/libexec/xora/laptop-files
if [[ "$(uname -m)" == aarch64 ]]; then
    dnf5 -y install dislocker fuse-dislocker ntfs-3g || dnf5 -y install dislocker ntfs-3g
    command -v dislocker-fuse
    systemctl enable xora-laptop-files.service
fi
install -D -m 0644 /src/livesys-session-extra /var/lib/livesys/livesys-session-extra
echo "XORA release $(rpm -E %fedora)" > /etc/system-release

# The installer's own look: XORA's mark and purple instead of Fedora's blue.
sed -i 's/^VARIANT_ID=.*/VARIANT_ID=xora/' /usr/lib/os-release
grep -q '^VARIANT_ID=xora' /usr/lib/os-release || echo VARIANT_ID=xora >> /usr/lib/os-release
mkdir -p /usr/share/cockpit/branding/fedora-xora
cp /src/cockpit/branding.css /usr/share/cockpit/branding/fedora-xora/
magick -background none -density 600 /usr/share/xora/xora-mark.svg -resize 256x256 \
    /usr/share/cockpit/branding/fedora-xora/logo.png
cp /usr/share/cockpit/branding/fedora-xora/logo.png /usr/share/cockpit/branding/fedora-xora/apple-touch-icon.png

# The computer's drive is always locked.
python3 /src/lock-drive.py

# What gets installed, shared by the installer and the automatic test.
mkdir -p /usr/share/xora/installer
sed "s|@TRACK@|${TRACK}|g" /src/xora.ks > /usr/share/xora/installer/xora.ks
echo '%include /usr/share/xora/installer/xora.ks' >> /usr/share/anaconda/interactive-defaults.ks
grep -r . /etc/anaconda/profile.d/fedora-k*.conf /etc/anaconda/profile.d/fedora.conf || true

# Room for the installer to work in, since the stick itself can't be written to.
rm -rf /var/tmp && mkdir -p /var/tmp
rm -rf /mnt && mkdir -p /mnt
systemctl enable var-tmp.mount
rm -f /etc/localtime && systemd-firstboot --timezone UTC

# These belong to an installed computer, not to a stick.
for u in xora-first-boot-apps.service bootloader-update.service rpm-ostree-countme.service \
    rpm-ostree-countme.timer flatpak-add-fedora-repos.service; do
    systemctl disable "${u}" 2>/dev/null || true
done
systemctl --global disable xora-update-check.timer xora-backup.timer xora-phone-sync.timer

# "Install XORA" and "Check This Computer" first in the dock.
layout=/usr/share/plasma/look-and-feel/org.xora.desktop/contents/layouts/org.kde.plasma.desktop-layout.js
sed -i 's|^    "applications:org.kde.kdeconnect.sms.desktop",|    "applications:xora-install.desktop",\n    "applications:xora-check.desktop",\n&|' "${layout}"
grep -q xora-install.desktop "${layout}"

# Start-up files, laid out like Fedora's own ISOs, so Secure Boot stays on.
mkdir -p /boot/efi
cp -av /usr/lib/efi/*/*/EFI /boot/efi/
cp -v "/boot/efi/EFI/fedora/${GCD}" "/boot/efi/EFI/BOOT/${GRUB}"
rm -v /boot/efi/EFI/BOOT/fb*.efi
test -f "/boot/efi/EFI/BOOT/${BOOT}"
mkdir -p /usr/lib/bootc-image-builder
cp /src/iso.yaml /usr/lib/bootc-image-builder/iso.yaml
dnf5 clean all
