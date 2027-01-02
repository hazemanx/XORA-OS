#!/bin/bash
# Which graphics drivers the start-up files carry: the password prompt needs one.
K="$(ls /usr/lib/modules | head -1)"; lsinitrd "/usr/lib/modules/$K/initramfs.img" > /tmp/l
echo "== start-up files on $(uname -m)"; grep -oE "drivers/(gpu/drm|phy|video|usb/host|hid|platform)/[^ ]*\.ko" /tmp/l | sort | head -90
grep -cE "plymouth" /tmp/l; grep -E "^CONFIG_DRM_(SIMPLEDRM|VIRTIO_GPU|MSM|ROCKCHIP|FBDEV_EMULATION)=" "/usr/lib/modules/$K/config"; ls /usr/lib/bootc/kargs.d; cat /usr/lib/bootc/kargs.d/*; cat /usr/share/plymouth/plymouthd.defaults
