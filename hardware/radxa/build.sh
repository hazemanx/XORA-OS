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

# --- Lighter: only what the ARM computers we care about can use ---------------
# Kept: Rockchip (ROCK 5), Qualcomm (Dragon Q6A, Snapdragon computers) and AMD
# (Radeon cards on an ARM board today, AMD's own ARM chips if they come).
# Wi-Fi firmware all stays: these boards take any M.2 Wi-Fi card.
size() { du -xsm /usr | cut -f1; }
BEFORE="$(size)"
for p in nvidia-gpu-firmware intel-gpu-firmware; do
    rpm -e "${p}" || echo "kept ${p}"
done
# Board descriptions for other chip makers' boards.
find "/usr/lib/modules/${KVER}/dtb" -mindepth 1 -maxdepth 1 ! -name rockchip ! -name qcom -exec rm -rf {} +
# Rebuild the start-up files without the drivers for those graphics chips.
OLD="$(stat -c %s "/usr/lib/modules/${KVER}/initramfs.img")"
DRACUT_NO_XATTR=1 dracut --force --no-hostonly --reproducible --add ostree --zstd \
    --omit-drivers "nouveau amdgpu radeon i915 xe msm" \
    --kver "${KVER}" "/usr/lib/modules/${KVER}/initramfs.img"
chmod 0600 "/usr/lib/modules/${KVER}/initramfs.img"
echo "start-up files: $((OLD/1000000)) MB -> $(($(stat -c %s "/usr/lib/modules/${KVER}/initramfs.img")/1000000)) MB"
# The files have to match the driver: a Radeon or Adreno chip without them shows
# only a basic picture. (The driver also names chips that aren't out yet, so a
# few missing ones are normal; the ones checked here are on sale.)
{
    echo "== AMD and Qualcomm on ARM =="
    n=0; gone=0
    while read -r f; do n=$((n+1)); ls "/usr/lib/firmware/${f}"* > /dev/null 2>&1 || gone=$((gone+1)); done \
        < <(modinfo -k "${KVER}" -F firmware amdgpu | sort -u)
    echo "amdgpu asks for ${n} files, ${gone} not there; $(du -sm /usr/lib/firmware/amdgpu | cut -f1) MB"
    echo "qcom: $(du -sm /usr/lib/firmware/qcom | cut -f1) MB, boards: $(find "/usr/lib/modules/${KVER}/dtb/qcom" -name '*.dtb' | wc -l)"
    find "/usr/lib/modules/${KVER}/dtb/qcom" -name '*radxa*.dtb' -printf 'board: %f\n' | sort
} | tee -a "${REPORT}"
for f in amdgpu/beige_goby_sos.bin amdgpu/psp_13_0_7_sos.bin amdgpu/gc_11_0_1_pfp.bin qcom/a660_sqe.fw; do
    ls "/usr/lib/firmware/${f}"* || { echo "missing chip file: ${f}"; exit 1; }
done
echo "LIGHTER radxa: ${BEFORE} MB -> $(size) MB"
