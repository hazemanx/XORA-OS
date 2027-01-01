#!/bin/bash
# XORA for PC (AMD/Intel graphics). No extra drivers needed.

set -ouex pipefail

# Universal Blue signs its kernel with its own key, which a normal PC doesn't
# know, so with Secure Boot on (most PCs) XORA would refuse to start until a
# blue "enroll key" screen was answered. This image adds no outside drivers,
# so use Fedora's original, signed copy of the very same kernel instead.
KVER="$(rpm -q --qf '%{version}-%{release}.%{arch}' kernel-core)"
V="${KVER%%-*}"; R="${KVER#*-}"; A="${R##*.}"; R="${R%.*}"
W="$(mktemp -d)"
curl -fsSL --retry 8 --retry-all-errors --retry-delay 5 -o "${W}/k.rpm" \
    "https://kojipkgs.fedoraproject.org/packages/kernel/${V}/${R}/${A}/kernel-core-${KVER}.rpm"
rpm -qp --qf '%{name}-%{version}-%{release}.%{arch}\n' "${W}/k.rpm" | grep -qx "kernel-core-${KVER}"
(cd "${W}" && rpm2cpio k.rpm | cpio -idm "./lib/modules/${KVER}/vmlinuz" "./usr/lib/modules/${KVER}/vmlinuz")
NEW="$(find "${W}" -name vmlinuz -type f | head -1)"
python3 - "${NEW}" "${KVER}" <<'PY'
import sys
d = open(sys.argv[1], "rb").read()
assert b"Fedora Secure Boot" in d or b"fedoraca" in d or b"Fedora Project" in d, "not signed by Fedora"
PY
install -m 0755 "${NEW}" "/usr/lib/modules/${KVER}/vmlinuz"
rm -rf "${W}"

# The step that opens a locked drive on its very first start.
bash /ctx/parts/start-files.sh
