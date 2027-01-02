# What the XORA installer puts on the computer: the copy on the stick, which
# then gets its updates from @TRACK@.

# An older Fedora-based system on a reused start-up partition would make the
# start-up loader's setup fail.
%pre-install --erroronfail
rm -rf /mnt/sysroot/boot/efi/EFI/fedora
%end

# --stateroot: the folder XORA lives in on the disk. Without the name, the
# installer looks for it in the wrong place and ends with an error.
bootc --stateroot=default --source-imgref=containers-storage:@TRACK@ --target-imgref=@TRACK@

# quiet rhgb: a calm start instead of scrolling text (Esc still shows it).
bootloader --append "rootflags=compress=zstd:1 quiet rhgb"

%post --log=/var/log/xora-install.log
systemctl disable flatpak-add-fedora-repos.service || :
# The installer can decide "text only" when it doesn't recognise the sign-in
# screen (it did on ARM). XORA always starts to the desktop.
systemctl get-default || :
ln -sfn /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target
%end

# A laptop's own chip files, copied from its Windows when the stick started.
%post --nochroot --log=/tmp/xora-laptop.log
for d in /mnt/sysimage/ostree/deploy/default/deploy/*.0; do [ -d "$d" ] && /usr/libexec/xora/laptop-files keep "$d"; done
%end

# The lock's last step, from outside the new system: it gets its own key, and the
# start-up partition a one-time one for the very first start. Only when XORA
# locked the drive itself; a disk someone divided up by hand is left as they made it.
%post --nochroot --erroronfail --log=/tmp/xora-drive.log
set -x    # paths only, never the key itself
[ -s /run/xora-drive-key ] || exit 0
up="$(findmnt -nro SOURCE --target /mnt/sysimage | sed 's/\[.*//' | head -n1)"
dev="/dev/$(lsblk -nrso NAME,FSTYPE "$up" | awk '$2=="crypto_LUKS"{print $1; exit}')"
var="$(find /mnt/sysimage/ostree/deploy -mindepth 2 -maxdepth 2 -name var -type d | head -n1)"
[ -b "$dev" ] && [ -n "$var" ] || { echo "drive: $up $dev $var"; exit 1; }
mount -o remount,rw /mnt/sysimage; mount -o remount,rw /mnt/sysimage/boot
/usr/libexec/xora/drive-lock install "$dev" "$(dirname "$var")" /mnt/sysimage/boot || exit 1
rm -f /run/xora-drive-key
%end
