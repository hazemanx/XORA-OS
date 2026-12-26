#!/bin/bash
# System packages added to or removed from the base.
# Rule: RPMs only for things that must be part of the OS. User apps are Flatpaks.
# Every package added must justify itself against the speed budget.

set -ouex pipefail

# "Save As" and "Send to Phone As" in Files (see /usr/libexec/xora/convert-as).
# Nothing here runs in the background; each tool runs only while converting.
#   ImageMagick: photos to JPEG, PNG or PDF, and several photos into one PDF.
#   ffmpeg:      smaller videos for phones, music to MP3 or FLAC. Added only if
#                the base doesn't already ship one (Fedora's codec-safe build).
#   poppler-utils: text out of PDFs.
# Word and PDF from documents need LibreOffice, which is large, so it's an
# add-on; those menu items appear only once it's installed.
dnf5 -y install --setopt=install_weak_deps=False ImageMagick poppler-utils
command -v ffmpeg || dnf5 -y install --setopt=install_weak_deps=False ffmpeg-free

# Office essentials (see docs/PHASE-NEXT.md, step 3). Office and Mail apps
# install as Flatpaks on first boot (features/catalog.json, tier "default").
#   Fonts with the same sizes as Microsoft's (Calibri, Cambria, Arial, Times,
#   Courier), so Word and PowerPoint files keep their layout.
#   VPN: Cisco AnyConnect, Palo Alto GlobalProtect, Fortinet, Pulse
#   (OpenConnect) and OpenVPN, set up from the Wi-Fi menu. WireGuard is built in.
#   Scanners: network scanners without drivers, and a simple Scanner app.
# Printing needs nothing new: the print service starts only when something
# prints (cups.socket), see 30-services.sh.
dnf5 -y install --setopt=install_weak_deps=False --skip-unavailable \
    google-carlito-fonts google-crosextra-caladea-fonts \
    liberation-sans-fonts liberation-serif-fonts liberation-mono-fonts \
    NetworkManager-openconnect plasma-nm-openconnect \
    NetworkManager-openvpn plasma-nm-openvpn \
    sane-airscan skanpage

# Phone Sync: rsync copies, sshfs lets Phone (KDE Connect) open the phone's
# storage over Wi-Fi. Both are small; skipped if the base already has them.
for p in rsync sshfs; do
    command -v "${p}" > /dev/null || dnf5 install -y --skip-unavailable "${p}"
done

# Software Update reads version labels with skopeo. Backups use restic (one
# program; stores only what changed, on any drive). iPhone photos by cable use
# libimobiledevice and ifuse. All run only while they're doing a job.
dnf5 -y install --setopt=install_weak_deps=False \
    skopeo restic ifuse libimobiledevice-utils usbmuxd libnotify
