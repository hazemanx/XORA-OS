#!/bin/bash
# Keeps the compiled window plugins (see kwin-effects/build.sh) in step with
# KWin and Qt. Takes the same full update the plugin stage built against; if the versions still differ, removes the compiled plugins so
# nothing mismatched ever ships.

set -ouex pipefail

REC=/usr/share/xora/kwin-effects-built-against.txt
[[ -f "${REC}" ]] || exit 0

# Upgrade everything (not only Qt and KWin): a partial upgrade mixed a new Qt
# with older KDE libraries and the desktop could not start. The kernel stays
# as the base image ships it, because hardware drivers (akmods) match it.
dnf5 -y upgrade --exclude='kernel*' || true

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
