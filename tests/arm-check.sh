#!/bin/bash
# Lists what the ARM image contains, and fails if a core XORA piece is missing
# or any compiled program in the XORA layer isn't native ARM.
set -u
bad=0
want() { if [[ -e "$1" ]]; then echo "yes  $2"; else echo "NO   $2 ($1)"; [[ "${3:-}" == optional ]] || bad=1; fi; }
echo "== $(uname -m) =="; cat /usr/share/xora/arm.txt
echo "== XORA pieces =="
for w in /usr/share/plasma/plasmoids/org.xora.*; do echo "yes  $(basename "$w")"; done
want /usr/libexec/xora/xora-quicklook "Quick Look"
want /usr/bin/ancs-client "iPhone notifications"
want /usr/bin/uxplay "iPhone mirroring"
want /usr/lib/xora/bin/imsg "iPhone texts" optional
want /usr/lib/xora/scrcpy/scrcpy "Android mirroring"
want /usr/libexec/xora/xora-hub "Software Update, Backups, Phone"
want /usr/bin/restic "Backup engine"
want /usr/bin/ifuse "iPhone by cable"
want /usr/libexec/openssh/sftp-server "XORA Drive: file helper (openssh-server)"
want /usr/bin/bwrap "XORA Drive: the wall around it"
want /usr/bin/sshfs "XORA Drive: shows it as a folder"
want /usr/bin/fusermount3 "XORA Drive: lets go of it"
miss="$(ldd /usr/lib/xora/scrcpy/scrcpy /usr/libexec/xora/xora-hub | grep "not found")"
[[ -z "$miss" ]] || { echo "NO   missing libraries: $miss"; bad=1; }
/usr/lib/xora/scrcpy/scrcpy --version 2>&1 | head -1 || true
for t in rpm-ostreed-automatic.timer flatpak-system-update.timer bootc-fetch-apply-updates.timer; do
    [[ "$(systemctl is-enabled $t 2>&1)" == masked ]] && echo "yes  $t off" || { echo "NO   $t could install by itself"; bad=1; }
done
want /usr/lib/systemd/system/plasma-setup.service.d/xora-accounts.conf "Password file labels (without them nobody can sign in)"
want /usr/bin/firefox Browser
want /usr/bin/ffmpeg ffmpeg
want /usr/share/kwin/scripts/xora-snap "Snap picker"
echo "== Window effects =="; cat /usr/share/xora/kwin-effects.txt
[[ "$(grep -c . /usr/share/xora/kwin-effects.txt)" -ge 3 ]] || { echo "NO   some window effects missing"; bad=1; }
echo "== H.264 =="; ffmpeg -hide_banner -encoders 2> /dev/null | grep -E '264|265' || { echo "NO   H.264 encoder"; bad=1; }
echo "== Not ARM =="
# ELF machine type is byte 18: 0xb7 = aarch64, 0x3e = Intel/AMD.
while read -r f; do
    [[ "$(head -c4 "$f" 2> /dev/null | tail -c3)" == ELF ]] || continue
    m="$(od -An -tx1 -j18 -N1 "$f" | tr -d ' ')"
    [[ "$m" == b7 ]] || { echo "NOT ARM ($m): $f"; bad=1; }
done < <(find /usr/lib/xora /usr/libexec/xora /usr/bin/ancs-client /usr/lib64/qt6/plugins/kwin -type f 2> /dev/null)
echo "== Packages: $(rpm -qa | wc -l), leftovers from Intel: $(rpm -qa --qf '%{ARCH}\n' | grep -cE 'x86|i686') =="
exit "$bad"
