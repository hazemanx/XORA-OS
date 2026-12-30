#!/bin/bash
# What does XORA do when something crashes, hangs or overheats? Read-only.
h() { echo; echo "## $*"; }
. /etc/os-release; echo "$PRETTY_NAME $(uname -m)"; K=$(ls /usr/lib/modules | tail -1); C=/usr/lib/modules/$K/config; echo "kernel $K"
h kernel; grep -E '^(# )?CONFIG_(WATCHDOG|SOFTLOCKUP_DETECTOR|HARDLOCKUP_DETECTOR|BOOTPARAM_SOFTLOCKUP_PANIC|BOOTPARAM_HARDLOCKUP_PANIC|DETECT_HUNG_TASK|PANIC_TIMEOUT|PANIC_ON_OOPS|PSTORE|EFI_VARS_PSTORE|PSTORE_RAM|THERMAL|THERMAL_EMERGENCY_POWEROFF_DELAY_MS|CPU_THERMAL|THERMAL_OF|QCOM_TSENS|QCOM_SPMI_TEMP_ALARM|QCOM_WDT|ARM_SMMU|IOMMU_DEFAULT_DMA_STRICT|IOMMU_DEFAULT_DMA_LAZY|FUSE_FS|USERFAULTFD|MODULE_SIG|SECURITY_SELINUX|SECURITY_LOCKDOWN_LSM|RUST|PREEMPT|PREEMPT_LAZY|PREEMPT_DYNAMIC|MEMCG|NTSYNC|DRM_MSM|DRM_PANIC|INTEL_IOMMU)[ =]' $C
h sysctl; grep -rhE 'panic|hung|watchdog|softlockup|sysrq' /usr/lib/sysctl.d /etc/sysctl.d /etc/sysctl.conf 2>/dev/null | grep -v '^#'; cat /usr/lib/bootc/kargs.d/* 2>/dev/null
h systemd; grep -rhE '^[^#]*(Watchdog|DefaultRestart|DefaultOOM|DefaultMemory|DefaultTimeoutStop)' /usr/lib/systemd/system.conf /usr/lib/systemd/system.conf.d /etc/systemd/system.conf* /usr/lib/systemd/user.conf* 2>/dev/null
for u in systemd-oomd.service thermald.service greenboot-healthcheck.service bootc-fetch-apply-updates.timer systemd-pstore.service systemd-coredump.socket mcelog.service rasdaemon.service smartd.service fwupd.service boot-complete.target systemd-boot-check-no-failures.service; do printf '%-45s %s\n' $u "$(systemctl is-enabled $u 2>&1 | head -1)"; done
grep -rhE '^[^#]*OOM' /usr/lib/systemd/oomd.conf* /usr/lib/systemd/system/*.slice.d /usr/lib/systemd/user/*.slice.d /usr/lib/systemd/system/user@.service.d 2>/dev/null | sort | uniq -c
h coredumps; cat /usr/lib/systemd/coredump.conf /etc/systemd/coredump.conf.d/* /usr/lib/systemd/coredump.conf.d/* 2>/dev/null | grep -vE '^#|^$'; grep -rh core_pattern /usr/lib/sysctl.d
h "desktop pieces that restart themselves"; for u in plasma-plasmashell plasma-kwin_wayland plasma-krunner plasma-powerdevil plasma-kglobalaccel xdg-desktop-portal pipewire wireplumber; do f=/usr/lib/systemd/user/$u.service; printf '%-28s %s\n' $u "$(grep -hE '^(Restart|WatchdogSec|StartLimit|Slice)' $f 2>/dev/null | tr '\n' ' ')"; done
for u in NetworkManager bluetooth upower plasmalogin sddm udisks2 polkit dbus-broker; do printf '%-28s %s\n' $u "$(systemctl cat $u.service 2>/dev/null | grep -hE '^(Restart|WatchdogSec)' | tr '\n' ' ')"; done
grep -n 'WAYLAND_RESTART\|kwin_wayland_wrapper' -r /usr/lib/systemd/user/plasma-kwin_wayland.service
h packages; rpm -q greenboot thermald rasdaemon power-profiles-daemon kdump-utils kexec-tools smartmontools lm_sensors plasma-drkonqi 2>&1
