#!/bin/bash
# Makes a pretend Windows drive with known contents, for trying Migration.
#   make-pc.sh IMAGE     (needs sudo, ntfs-3g, python3-hivex, curl)
# What the report must say about it is in expect.py, next to this.
set -euo pipefail
IMG="$1"; T="$(mktemp -d)"; M="${T}/m"; mkdir "${M}"
rm -f "${IMG}"; truncate -s 700M "${IMG}"
mkntfs -q -F -f -L "Windows" "${IMG}"
sudo ntfs-3g "${IMG}" "${M}" -o streams_interface=none
sudo mkdir -p "${M}/Windows/System32/config" "${M}/Program Files/WindowsApps/5319275A.WhatsAppDesktop_2.2.0.0_x64__cv1g1gvanyjgm" \
    "${M}/Program Files/WindowsApps/Microsoft.VCLibs.140.00_14.0.0.0_x64__8wekyb3d8bbwe" "${M}/Users/Public/Documents" "${M}/Users/Default"
# A laptop maker's own chip file, where Windows keeps it.
sudo mkdir -p "${M}/Windows/System32/DriverStore/FileRepository/xora_test.inf_arm64"; echo chip | sudo tee "${M}/Windows/System32/DriverStore/FileRepository/xora_test.inf_arm64/XoraTest.mbn" > /dev/null
S="${M}/Users/Sam"
sudo mkdir -p "${S}"/{Documents/Shop/2025,Pictures/Beach,Music,Videos,Downloads,AppData/Local/Big,OneDrive/Work}
w() { sudo dd if=/dev/urandom of="$1" bs=1024 count="$2" status=none; }
for i in 1 2 3; do w "${S}/Documents/Letter ${i}.docx" 20; done
w "${S}/Documents/Shop/Prices.xlsm" 40; w "${S}/Documents/Shop/2025/Books.QBW" 300; w "${S}/Documents/Shop/Logo.psd" 500; w "${S}/Documents/Shop/Flyer.PSD" 500
for i in 1 2 3 4 5; do w "${S}/Pictures/Beach/IMG_000${i}.JPG" 100; done
w "${S}/Music/Été à la plage.mp3" 200; w "${S}/Music/Old purchase.m4p" 200; w "${S}/Videos/Birthday.mp4" 900
w "${S}/AppData/Local/Big/cache.bin" 2000; w "${M}/Users/Public/Documents/shared.pdf" 10; printf x | sudo tee "${S}/Documents/desktop.ini" > /dev/null
# OneDrive: one file that's only online, one kept on the computer. Same labels Windows puts on them.
w "${S}/OneDrive/Work/Plan.docx" 20; w "${S}/OneDrive/Work/Online only.xlsx" 1
R=0x1a0000900400000000000000            # "belongs to a cloud folder"
sudo setfattr -h -n system.ntfs_attrib -v 0x20164000 "${S}/OneDrive/Work/Online only.xlsx"
for f in "Plan.docx" "Online only.xlsx"; do sudo setfattr -h -n system.ntfs_reparse_data -v ${R} "${S}/OneDrive/Work/${f}"; done
# Windows' own list of apps, made with hivex (not with the code being tested).
curl -fsSL --retry 5 -o "${T}/SOFTWARE" https://raw.githubusercontent.com/libguestfs/hivex/v1.3.23/images/minimal
cp "${T}/SOFTWARE" "${T}/NTUSER.DAT"; chmod 644 "${T}/SOFTWARE" "${T}/NTUSER.DAT"
python3 "$(dirname "$0")/make-hive.py" "${T}/SOFTWARE" "${T}/NTUSER.DAT"
sudo cp "${T}/SOFTWARE" "${M}/Windows/System32/config/SOFTWARE"; sudo cp "${T}/NTUSER.DAT" "${S}/NTUSER.DAT"
sudo umount "${M}"; rm -rf "${T}"
