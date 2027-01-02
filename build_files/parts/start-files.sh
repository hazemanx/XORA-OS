#!/bin/bash
# Makes the start-up files again, now that XORA's own step is in them.
# XORA_LEAVE_OUT: graphics drivers this product doesn't need that early.
set -ouex pipefail
KVER="$(ls /usr/lib/modules | head -1)"; F="/usr/lib/modules/${KVER}/initramfs.img"
OLD="$(stat -c %s "$F")"
DRACUT_NO_XATTR=1 dracut --force --no-hostonly --reproducible --add ostree --zstd \
    ${XORA_LEAVE_OUT:+--omit-drivers "${XORA_LEAVE_OUT}"} --kver "${KVER}" "$F"
chmod 0600 "$F"
L="$(lsinitrd "$F")"; for w in xora-first-start.service plymouth/themes/xora/xora.script plymouth/script.so; do [[ "$L" == *"$w"* ]]; done
echo "start-up files: $((OLD/1000000)) MB -> $(($(stat -c %s "$F")/1000000)) MB"
