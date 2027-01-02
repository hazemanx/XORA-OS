#!/bin/bash
# So ARM laptops made for Windows start by themselves. These computers don't tell
# the system what parts they have. Stubble, a small step in front of the system,
# recognises the model and hands over its description. Any other computer passes
# straight through. One line here per laptop we've chosen to support.
# The result isn't signed yet, so Secure Boot has to be off on these laptops.
set -ouex pipefail
LAPTOPS=(x1e80100-dell-latitude-7455)
KVER="$(ls /usr/lib/modules | head -1)"; M="/usr/lib/modules/${KVER}"
W="$(mktemp -d)"; cd "$W"       # the tools are only unpacked here, never installed
dnf5 download --destdir . stubble systemd-ukify python3-pefile
for r in *.rpm; do rpm2cpio "$r" | cpio -idm --quiet; done
mkdir ids; D=()
for l in "${LAPTOPS[@]}"; do cp "usr/share/stubble/hwids/$l.json" ids/; D+=(--devicetree-auto="$M/dtb/qcom/$l.dtb"); done
PYTHONPATH="$(echo "$W"/usr/lib/python3*/site-packages)" python3 usr/bin/ukify build --stub=usr/lib/stubble/stubble.efi \
    --linux="$M/vmlinuz" "${D[@]}" --hwids=ids --uname="$KVER" --output=new
python3 - new "$M/vmlinuz" "${#LAPTOPS[@]}" <<'PY'
import struct, sys
d, old = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read()
pe, = struct.unpack_from("<I", d, 60); n, = struct.unpack_from("<H", d, pe + 6); o, = struct.unpack_from("<H", d, pe + 20)
s = {}
for i in range(n):
    name, size, _, _, at = struct.unpack_from("<8s4I", d, pe + 24 + o + 40 * i)
    s.setdefault(name.rstrip(b"\0").decode(), []).append(d[at:at + size])
assert s[".linux"][0][:len(old)] == old, "the system inside isn't the one we had"
assert len(s[".dtbauto"]) == int(sys.argv[3]) and ".hwids" in s
PY
install -m 0755 new "$M/vmlinuz"; cd /; rm -rf "$W"
echo "ARM laptops that start by themselves: ${LAPTOPS[*]}"
