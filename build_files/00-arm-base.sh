#!/bin/bash
# ARM only: put back what the PC base (Universal Blue) has and the ARM base
# doesn't, so every later script finds the same system. Does nothing on a PC.
set -ouex pipefail
[[ "$(uname -m)" == aarch64 ]] || exit 0

dnf5 -y install --setopt=install_weak_deps=False --skip-unavailable \
    firefox toolbox distrobox plasma-browser-integration speech-dispatcher-utils

# Full ffmpeg (H.264/H.265, used by Save As and Send to Phone As), from RPM
# Fusion. The repos are removed again, as in hardware/mac-intel/build.sh.
FEDORA="$(rpm -E %fedora)"
dnf5 -y install \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${FEDORA}.noarch.rpm"
if rpm -q ffmpeg-free > /dev/null; then
    dnf5 -y swap ffmpeg-free ffmpeg --allowerasing || echo "WARNING: kept ffmpeg-free"
else
    dnf5 -y install --allowerasing ffmpeg || echo "WARNING: no full ffmpeg"
fi
dnf5 -y remove rpmfusion-free-release
