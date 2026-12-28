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

# Build against the exact Qt, KDE and KWin versions the base image ships,
# without upgrading anything. Fedora's main repos only keep the newest
# developer files, so turn on Fedora's archive of past updates, where the
# matching versions live. (Upgrading instead mixed versions and broke the
# login screen and SSH in testing.) This stage is thrown away after the build.
dnf5 -y install fedora-repos-archive || true
dnf5 config-manager setopt updates-archive.enabled=1 || true

DEPS=(qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel
      kf6-kconfigwidgets-devel kf6-kcmutils-devel kf6-ki18n-devel kf6-kwindowsystem-devel
      kf6-knotifications-devel kf6-kio-devel kf6-kcrash-devel kf6-kguiaddons-devel
      kf6-kglobalaccel-devel kf6-kdeclarative-devel kdecoration-devel
      plasma-workspace-devel libplasma-devel kwin-devel dbus-devel)
PINNED=()
for d in "${DEPS[@]}"; do
    base="${d%-devel}"; base="${base%-private}"
    if v="$(rpm -q --qf '%{VERSION}-%{RELEASE}' "${base}" 2>/dev/null)"; then
        PINNED+=("${d}-${v}")
    else
        PINNED+=("${d}")
    fi
done
# Nothing already installed may be upgraded here, even as a side effect:
# a plugin built against newer KDE libraries than the image ships asks for
# functions the image doesn't have, and KWin quits on load (that took the
# login screen down in runs 22 to 26). Hiding every installed package name
# from the repos makes dnf pick developer files that match what's installed.
rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE}\n' | sort > /tmp/before.txt
KEEP="$(rpm -qa --qf '%{NAME},' | sed 's/,$//')"
dnf5 -y install --setopt=install_weak_deps=False --setopt="*.excludepkgs=${KEEP}" \
    git cmake gcc-c++ extra-cmake-modules libepoxy-devel wayland-devel libdrm-devel cargo pkgconf-pkg-config \
    "${PINNED[@]}" || true
rpm -qa --qf '%{NAME} %{VERSION}-%{RELEASE}\n' | sort > /tmp/after.txt
# Anything installed before that is gone or at another version now.
# (gpg-pubkey is skipped: it's signing keys, several share one name.)
CHANGED="$(comm -23 /tmp/before.txt /tmp/after.txt | grep -v '^gpg-pubkey ' || true)"
if [[ -n "${CHANGED}" ]]; then
    echo "WARNING: installing build tools changed shipped packages:"; echo "${CHANGED}"
fi

KWIN="$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin)"
QT="$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtbase)"
echo "Building against kwin ${KWIN}, qt6-qtbase ${QT}"
COMPILED=1
if [[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin-devel 2>/dev/null)" != "${KWIN}" ]] ||
   [[ "$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtbase-private-devel 2>/dev/null)" != "${QT}" ]] ||
   [[ -n "${CHANGED}" ]]; then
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

# XORA's own small Qt programs, built against the image's exact Qt like the
# plugins above: Quick Look, and the hub (Software Update, Backups, Phone).
QD="$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtdeclarative 2>/dev/null)"
for own in quicklook hub; do
    if [[ -n "${QD}" && "$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtdeclarative-devel 2>/dev/null)" == "${QD}" && -z "${CHANGED}" ]] &&
       cp -r "/ctx/${own}" "/tmp/${own}" &&
       cmake -S "/tmp/${own}" -B "/tmp/${own}/build" -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release &&
       cmake --build "/tmp/${own}/build" -j"$(nproc)" &&
       DESTDIR=/out cmake --install "/tmp/${own}/build"; then
        echo "Built ${own}"
    else
        echo "WARNING: ${own} not built (Qt developer files missing or mismatched)"
    fi
done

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

# iPhone notifications: ancs-client (MIT, codeberg.org/chf/ancs-client),
# built from a pinned release. It has no Fedora package for this release yet.
# The final image starts it only once an iPhone is paired.
ANCS_VER=1.1.4
if command -v cargo > /dev/null &&
   { for n in 1 2; do     # codeberg.org is sometimes away for a few minutes
      rm -rf /tmp/ancs
      git clone -q --depth 1 --branch "${ANCS_VER}" https://codeberg.org/chf/ancs-client.git /tmp/ancs && break
      git clone -q --depth 1 --branch "v${ANCS_VER}" https://codeberg.org/chf/ancs-client.git /tmp/ancs && break
      sleep $((n * 20)); done; [[ -d /tmp/ancs/.git ]]; } &&
   rm -f /tmp/ancs/rust-toolchain.toml /tmp/ancs/rust-toolchain &&
   (cd /tmp/ancs && CARGO_HOME=/tmp/cargo cargo build --release --locked 2>&1 | tail -20) &&
   [[ -x /tmp/ancs/target/release/ancs-client ]]; then
    install -D -m 0755 /tmp/ancs/target/release/ancs-client /out/usr/bin/ancs-client
    install -D -m 0644 /tmp/ancs/LICENSE* /out/usr/share/licenses/ancs-client/ 2>/dev/null ||
        { mkdir -p /out/usr/share/licenses/ancs-client; cp /tmp/ancs/LICENSE* /out/usr/share/licenses/ancs-client/ 2>/dev/null || true; }
    echo "Built ancs-client ${ANCS_VER}"
else
    # Codeberg has been away for a day at a time. This is the same version,
    # built here earlier (see build_files/parts/README.md).
    HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; P="${HERE}/parts/ancs-client-${ANCS_VER}.$(uname -m).xz"
    mkdir -p /out/usr/bin /out/usr/share/licenses/ancs-client
    if [[ -f "${P}" ]] && python3 -c 'import lzma,sys; open(sys.argv[2],"wb").write(lzma.open(sys.argv[1]).read())' "${P}" /out/usr/bin/ancs-client; then
        chmod 0755 /out/usr/bin/ancs-client; cp "${HERE}/parts/ancs-client.LICENSE" /out/usr/share/licenses/ancs-client/LICENSE
        echo "Kept copy of ancs-client ${ANCS_VER} used"
    else
        rm -f /out/usr/bin/ancs-client; echo "WARNING: ancs-client not built"
    fi
fi

# Every compiled file, so the final image can drop them if versions differ.
find /out -name '*.so' -printf '/%P\n' > /out/usr/share/xora/kwin-effects-compiled-files.txt

# Record the compiled effect ids so the look script can turn them on.
find /out -path '*kwin/effects/plugins/*.so' -printf '%f\n' 2>/dev/null | sed 's/\.so$//' >> "${LIST}"
echo "Effects to enable:"; cat "${LIST}"
