#!/bin/bash
# What the published image has for the Dell Latitude 7455 and for drive locking. Changes nothing.
h() { echo "== $*"; }; K="$(ls /usr/lib/modules | tail -1)"; M=/usr/lib/modules/$K
h kernel $K, $(uname -m)
h boards; find $M/dtb/qcom /usr/lib/modules/$K/dtb -name '*.dtb' 2>/dev/null | grep -iE 'x1e|x1p|dell|thena' | xargs -rn1 basename | sort -u | tr '\n' ' '; echo
h dell firmware; find /usr/lib/firmware/qcom/x1e80100 -type f 2>/dev/null | sed 's#.*/x1e80100/##' | sort | tr '\n' ' '; echo; ls /usr/lib/firmware/qcom | grep -iE 'gen70500|gen7' | tr '\n' ' '; echo
h wifi; ls -R /usr/lib/firmware/ath12k | grep -A3 WCN7850 | head; ls /usr/lib/firmware/qca | grep -i hmt | tr '\n' ' '; echo
h kernel options; for o in ARCH_QCOM DRM_MSM ATH12K CLK_X1E80100_GCC CLK_X1E80100_CAMCC PINCTRL_X1E80100 INTERCONNECT_QCOM_X1E80100 SND_SOC_X1E80100 QCOM_WDT ARM_SBSA_WATCHDOG I2C_HID_OF PHY_QCOM_QMP_COMBO QCOM_PMIC_GLINK BATTERY_QCOM_BATTMGR DRM_PANEL_EDP DM_CRYPT TCG_TIS TCG_CRB TCG_FTPM_TEE QCOM_TZMEM QCOM_QSEECOM; do grep -E "^CONFIG_$o=" $M/config || echo "$o: no"; done
h boot chooses the board; rpm -qa | grep -iE 'stubble|dtbloader|grub2-efi|shim|systemd-boot|ukify' | tr '\n' ' '; echo; ls /usr/lib/stubble* /usr/lib/systemd/boot/efi 2>/dev/null
h locking tools; rpm -q cryptsetup cryptsetup-libs tpm2-tss tpm2-tools plymouth plymouth-plugin-label systemd-udev dracut fido2-tools libfido2 argon2 2>&1 | tr '\n' ' '; echo; command -v systemd-cryptenroll cryptsetup plymouth systemd-homed; rpm -q plasmalogin plasma-login-manager plasma-setup pam systemd 2>&1 | tr '\n' ' '; echo
h locking in the start-up files; lsinitrd $M/initramfs.img 2>/dev/null | grep -E 'dm-crypt|cryptsetup|tpm2|plymouthd$|fido2|systemd-ask-password|x1e|ath12k|msm|qcom' | awk '{print $NF}' | sort -u | head -60; lsinitrd -m $M/initramfs.img 2>/dev/null | grep -E 'crypt|tpm|fido|plymouth'
h sign-in; ls /usr/lib/pam.d /etc/pam.d 2>/dev/null | grep -iE 'plasma|sddm|login' | tr '\n' ' '; for f in /etc/pam.d/plasmalogin* /usr/lib/pam.d/plasmalogin* /etc/pam.d/plasma-login*; do [[ -e $f ]] && { echo "-- $f"; cat "$f"; }; done; ls /usr/lib/security /usr/lib64/security | grep -iE 'systemd_loadkey|kwallet|exec'
