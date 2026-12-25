#!/bin/bash
# What takes up space in an ARM image: the total, the biggest packages, and
# folders. Run inside the image. Sizes are before btrfs compression.
echo "SIZE total_mb $(du -xsm --exclude=/proc --exclude=/sys --exclude=/sysroot / 2> /dev/null | cut -f1)"
echo "SIZE rpm_mb $(rpm -qa --qf '%{SIZE}\n' | awk '{s+=$1} END {print int(s/1e6)}') packages $(rpm -qa | wc -l)"
echo "== Folders (MB) =="; du -xm --max-depth=2 /usr 2> /dev/null | sort -rn | head -25
echo "== Firmware (MB) =="; du -xm --max-depth=1 /usr/lib/firmware 2> /dev/null | sort -rn | head -30
echo "== Modules (MB) =="; du -xm --max-depth=4 /usr/lib/modules 2> /dev/null | sort -rn | head -20
echo "== Biggest packages (MB) =="; rpm -qa --qf '%{SIZE} %{NAME}\n' | sort -rn | head -110 | awk '{printf "%d %s\n",$1/1e6,$2}'
