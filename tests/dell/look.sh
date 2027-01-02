set +e; echo START
K=$(rpm -q --qf '%{version}-%{release}.%{arch}' kernel-core); echo "kernel $K"; M=/usr/lib/modules/$K; ls -l $M/vmlinuz $M/initramfs.img
find $M/dtb/qcom | grep -iE "7455|7441|thena"; find $M/dtb/qcom -name 'x1*' | wc -l
echo "== loader"; dnf5 repoquery --quiet "kernel-dtb-loader*" --qf '%{name} %{evr} %{installsize} %{requires}\n' 2>&1 | head -20
V=${K%%-*}; R=${K#*-}; A=${R##*.}; R=${R%.*}; mkdir /tmp/k; cd /tmp/k
curl -fsSL --retry 5 -o l.rpm https://kojipkgs.fedoraproject.org/packages/kernel/$V/$R/$A/kernel-dtb-loader-$K.rpm && { rpm -qip l.rpm | head -30; rpm -qp --scripts --requires --provides --conflicts l.rpm; rpm -qplv l.rpm | head -60; rpm2cpio l.rpm | cpio -idm 2>/dev/null; F=$(find . -name 'vmlinuz*' | head -1); ls -l $F; file $F; python3 - "$F" $M/vmlinuz <<'P'
import sys,struct
for p in sys.argv[1:]:
    d=open(p,'rb').read(); o=struct.unpack_from('<I',d,60)[0]
    if d[o:o+4]!=b'PE\0\0': print(p,'not PE',d[:8]); continue
    n,=struct.unpack_from('<H',d,o+6); z,=struct.unpack_from('<H',d,o+20); q=o+24+z
    s=[d[q+40*i:q+40*i+8].rstrip(b'\0').decode() for i in range(n)]
    print(p,len(d),{x:s.count(x) for x in s}); print('7455' , d.count(b'latitude-7455'), 'sig', struct.unpack_from('<II',d,o+24+112+32))
P
}
echo "== start-up files"; lsinitrd $M/initramfs.img > /tmp/i; for m in msm dispcc-x1e gpucc-x1e panel-edp panel-samsung simpledrm i2c-qcom-geni i2c-hid-of hid-multitouch phy-qcom-edp phy-qcom-qmp-pcie nvme pcie-qcom ps883x pmic_glink gpio-sbu qcom_q6v5_pas ucsi_glink pwm_bl leds-qcom-lpg dm-crypt aes-ce qcom-geni spi-geni gpi pinctrl-x1e interconnect qnoc-x1e gcc-x1e tcsrcc rpmhpd qcom-rpmh-regulator nvmem_qcom-spmi-sdam ; do echo "$m: $(grep -oE "[^/ ]*$(sed 's/[-_]/[-_]/g' <<< $m)[^/ ]*\.ko[^ ]*" /tmp/i | tr '\n' ' ') | $(find $M -name "*.ko*" | grep -oE "[^/]*$(sed 's/[-_]/[-_]/g' <<< $m)[^/]*$" | tr '\n' ' ') | $(grep -E "$(sed 's/[-_]/[-_]/g' <<< $m)[^/]*\.ko" $M/modules.builtin | tr '\n' ' ')"; done
echo "== config"; grep -E "SIMPLEDRM|SYSFB|DRM_MSM=|DRM_PANEL_EDP|X1E80100|ATH12K=|EFI_ARMSTUB_DTB|PMIC_GLINK=|BATTERY_QCOM|UCSI_PMIC|CRYPTO_AES_ARM64|TYPEC_QCOM|QCOM_Q6V5_PAS|ZBOOT" $M/config
echo "== firmware"; ls -R /usr/lib/firmware/qcom/x1e80100 /usr/lib/firmware/qcom/gen70500* /usr/lib/firmware/ath12k/WCN7850 2>/dev/null | head -80; rpm -qa | grep -iE "qcom|ath1|qrtr|pd-mapper|rmtfs|tqftp|alsa-ucm|stubble|libcamera"
dnf5 repoquery --quiet "qcom*" "*pd-mapper*" "woa*" stubble --qf '%{name} %{evr} %{installsize} %{summary}\n'
echo "== msm in"; cp $M/initramfs.img /tmp/a; O="nouveau amdgpu radeon i915 xe"; time DRACUT_NO_XATTR=1 dracut --force --no-hostonly --reproducible --add ostree --zstd --omit-drivers "$O" --kver $K /tmp/b.img 2>&1 | tail -5; ls -l /tmp/b.img; lsinitrd /tmp/b.img | grep -iE "msm|panel|qcom/.*(mbn|sqe|gmu|fw)|ps883|glink" | head -40
