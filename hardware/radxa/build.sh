#!/bin/bash
# XORA for Radxa boards. First target: ROCK 5B / 5B+ (Rockchip RK3588).
#
# No extra drivers: Fedora's own kernel carries the RK3588 support, and the
# Mali graphics driver (panthor) with Mesa. This only checks that the image
# really has them, and says so in the build log and /usr/share/xora/arm.txt.
set -ouex pipefail

REPORT=/usr/share/xora/arm.txt
mkdir -p /usr/share/xora
KVER="$(rpm -q kernel-core --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n' | head -n 1)"
CFG="/usr/lib/modules/${KVER}/config"
{
    echo "kernel: ${KVER}"
    for o in DRM_PANTHOR DRM_ROCKCHIP ROCKCHIP_DW_HDMI_QP PCIE_ROCKCHIP_DW_HOST \
             PHY_ROCKCHIP_NANENG_COMBO_PHY SND_SOC_ROCKCHIP_I2S_TDM SND_SOC_ES8316 \
             VIDEO_ROCKCHIP_VDEC RTW89_8852BE ARM64_4K_PAGES; do
        grep -E "^CONFIG_${o}=" "${CFG}" || echo "CONFIG_${o}: MISSING"
    done
    find "/usr/lib/modules/${KVER}/dtb" -name 'rk3588*rock-5*.dtb' -printf 'board: %f\n' | sort
    find /usr/lib/firmware/arm/mali -name 'mali_csffw*' -printf 'gpu firmware: %P\n' 2> /dev/null | sort || true
} | tee "${REPORT}"
