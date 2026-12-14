#!/bin/bash
# Builds the third-party KWin plugins XORA ships, against this exact KWin.
# Output goes to /out and is copied into the final image.
# A plugin that fails to build is left out; it never breaks the image.
#
#   glass           - blur, tint and optional liquid (refraction) glass
#                     https://github.com/4v3ngR/kwin-effects-glass
#   rounded corners - all four window corners rounded, with an outline (GPL-3.0)
#                     https://github.com/matinlotfali/KDE-Rounded-Corners
#   geometry change - smooth animation when windows resize, snap or rearrange
#                     https://github.com/peterfajdiga/kwin4_effect_geometry_change

set -uo pipefail
mkdir -p /out/usr/share/xora
LIST=/out/usr/share/xora/kwin-effects.txt
: > "${LIST}"

# The developer files only exist for the newest Qt and KWin updates, so bring
# this stage fully up to date first (everything but the kernel). The final image does the same upgrade
# (build_files/05-match-kwin.sh) and checks the versions recorded here.
dnf5 -y upgrade --exclude='kernel*' || true

DEPS=(git cmake gcc-c++ extra-cmake-modules libepoxy-devel wayland-devel libdrm-devel
      qt6-qtbase-devel qt6-qtbase-private-devel
      kf6-kconfigwidgets-devel kf6-kcmutils-devel kf6-ki18n-devel kf6-kwindowsystem-devel
      kf6-knotifications-devel kf6-kio-devel kf6-kcrash-devel kf6-kguiaddons-devel
      kf6-kglobalaccel-devel kf6-kdeclarative-devel kdecoration-devel
      plasma-workspace-devel libplasma-devel kwin-devel)
dnf5 -y install "${DEPS[@]}" || true

KWIN="$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin)"
QT="$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtbase)"
echo "Building against kwin ${KWIN}, qt6-qtbase ${QT}"
COMPILED=1
if [[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin-devel 2>/dev/null)" != "${KWIN}" ]] ||
   [[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtbase-private-devel 2>/dev/null)" != "${QT}" ]]; then
    echo "WARNING: developer files do not match KWin/Qt; skipping compiled plugins"
    COMPILED=0
fi
printf 'kwin=%s\nqt6-qtbase=%s\n' "${KWIN}" "${QT}" > /out/usr/share/xora/kwin-effects-built-against.txt

build() {
    local name="$1" url="$2"; shift 2
    if git clone -q --depth 1 "${url}" "/tmp/${name}" &&
       cmake -S "/tmp/${name}" -B "/tmp/${name}/build" -DCMAKE_INSTALL_PREFIX=/usr \
             -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF "$@" &&
       cmake --build "/tmp/${name}/build" -j"$(nproc)" &&
       DESTDIR=/out cmake --install "/tmp/${name}/build"; then
        echo "Built ${name}"
    else
        echo "WARNING: ${name} failed to build and is left out"
    fi
}

if [[ "${COMPILED}" == 1 ]]; then
    build glass https://github.com/4v3ngR/kwin-effects-glass
    build rounded-corners https://github.com/matinlotfali/KDE-Rounded-Corners
fi

# Geometry Change is a script effect: no compiling, just its package folder.
if git clone -q --depth 1 https://github.com/peterfajdiga/kwin4_effect_geometry_change /tmp/geometry; then
    META="$(find /tmp/geometry -name metadata.json -path '*package*' | head -n 1)"
    if [[ -n "${META}" ]]; then
        ID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Id"])' "${META}")"
        mkdir -p "/out/usr/share/kwin/effects/${ID}"
        cp -r "$(dirname "${META}")/." "/out/usr/share/kwin/effects/${ID}/"
        echo "${ID}" >> "${LIST}"
        echo "Added ${ID}"
    else
        echo "WARNING: geometry change package not found"
    fi
fi

# Every compiled file, so the final image can drop them if versions differ.
find /out -name '*.so' -printf '/%P\n' > /out/usr/share/xora/kwin-effects-compiled-files.txt

# Record the compiled effect ids so the look script can turn them on.
find /out -path '*kwin/effects/plugins/*.so' -printf '%f\n' 2>/dev/null | sed 's/\.so$//' >> "${LIST}"
echo "Effects to enable:"; cat "${LIST}"
