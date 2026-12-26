#!/bin/bash
# scrcpy (Apache-2.0, github.com/Genymobile/scrcpy) for ARM, from a pinned
# release. The part that runs on the phone is the official file, unchanged:
# it's the same for every computer.
set -euo pipefail
VER=v5.1
COMMIT=3d624f8bab1295f3e8afc104296024128f62189a
SERVER_SHA=7adb82c9634e015df3b34d7eef44a2a0fde4cd2a5d302a886e438e47f15c1739
dnf5 -y install --setopt=install_weak_deps=False git gcc meson pkgconf-pkg-config \
    SDL3-devel libavformat-free-devel libavcodec-free-devel libavutil-free-devel \
    libswresample-free-devel libusb1-devel libdrm-devel libva-devel
git clone -q --depth 1 --branch "${VER}" https://github.com/Genymobile/scrcpy.git /tmp/scrcpy
[[ "$(git -C /tmp/scrcpy rev-parse HEAD)" == "${COMMIT}" ]]
curl -sSfL --retry 3 -o /tmp/scrcpy-server \
    "https://github.com/Genymobile/scrcpy/releases/download/${VER}/scrcpy-server-${VER}"
echo "${SERVER_SHA}  /tmp/scrcpy-server" | sha256sum -c -
cd /tmp/scrcpy
# No webcam output (v4l2): it needs libavdevice, which nothing else here uses.
meson setup build --buildtype=release --strip -Db_lto=true -Dv4l2=false \
    -Dcompile_server=false -Dprebuilt_server=/tmp/scrcpy-server
ninja -C build
D=/out/usr/lib/xora/scrcpy
install -D -m 0755 build/app/scrcpy "${D}/scrcpy"
install -D -m 0644 /tmp/scrcpy-server "${D}/scrcpy-server"
install -D -m 0644 LICENSE "${D}/LICENSE"
install -D -m 0644 LICENSE /out/usr/share/licenses/xora-phone-link/scrcpy-LICENSE
strip "${D}/scrcpy"
