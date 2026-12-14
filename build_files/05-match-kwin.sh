#!/bin/bash
# Keeps the compiled window plugins (see kwin-effects/build.sh) in step with
# KWin and Qt: if the versions ever differ from what the plugin stage built
# against, removes the compiled plugins so nothing mismatched ever ships.

set -ouex pipefail

REC=/usr/share/xora/kwin-effects-built-against.txt
[[ -f "${REC}" ]] || exit 0

# Nothing is upgraded here: the image keeps the exact versions the base ships.

KWIN="$(rpm -q --qf '%{VERSION}-%{RELEASE}' kwin)"
QT="$(rpm -q --qf '%{VERSION}-%{RELEASE}' qt6-qtbase)"
if [[ "kwin=${KWIN}" != "$(sed -n 1p "${REC}")" || "qt6-qtbase=${QT}" != "$(sed -n 2p "${REC}")" ]]; then
    echo "WARNING: KWin/Qt differ from what the plugins were built against; removing them"
    while read -r f; do
        [[ -n "${f}" ]] || continue
        rm -f "${f}"
        sed -i "/^$(basename "${f}" .so)\$/d" /usr/share/xora/kwin-effects.txt
    done < /usr/share/xora/kwin-effects-compiled-files.txt
fi

# Last check, against the real libraries of this image: every compiled plugin
# must find every function it uses (KWin quits on a plugin that doesn't).
# Names KWin itself provides are fine; anything else missing drops the plugin.
nm -D --defined-only /usr/bin/kwin_wayland 2>/dev/null | awk '{print $3}' | sort -u > /tmp/kwin-syms.txt || true
while read -r f; do
    [[ -f "${f}" ]] || continue
    MISSING="$(LD_LIBRARY_PATH=/usr/lib64 ldd -r "${f}" 2>&1 | sed -n 's/^undefined symbol: \([^ \t]*\).*/\1/p' | sort -u | comm -23 - /tmp/kwin-syms.txt || true)"
    if [[ -n "${MISSING}" ]]; then
        echo "WARNING: ${f} uses functions this image lacks; removing it:"; echo "${MISSING}" | head -5
        rm -f "${f}"
        sed -i "/^$(basename "${f}" .so)\$/d" /usr/share/xora/kwin-effects.txt
    fi
done < /usr/share/xora/kwin-effects-compiled-files.txt
