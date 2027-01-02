set +e; echo START
K=$(rpm -q --qf '%{version}-%{release}.%{arch}' kernel-core); M=/usr/lib/modules/$K
rpm -qa | sort > /tmp/before; dnf5 -y install --setopt=install_weak_deps=False stubble systemd-ukify qcom-firmware-extract 2>&1 | tail -30; rpm -qa | sort | comm -13 /tmp/before -
rpm -ql stubble qcom-firmware-extract; rpm -qi stubble | grep -iE "license|url"; find / -xdev -path /proc -prune -o -name '*7455*' -print -o -name '*hwids*' -print 2>/dev/null | head
J=$(find /usr/share/stubble /usr/lib/stubble -name '*7455*.json' 2>/dev/null | head -1); cat "$J"; cat $(rpm -ql qcom-firmware-extract | grep bin) | head -260
stat -c %s $M/dtb/qcom/x1e80100-dell-latitude-7455.dtb
S=$(rpm -ql stubble | grep -E '\.efi' | head -1); mkdir /tmp/h; cp "$J" /tmp/h
ukify build --stub="$S" --linux=$M/vmlinuz --devicetree-auto=$M/dtb/qcom/x1e80100-dell-latitude-7455.dtb --hwids=/tmp/h --uname="$K" --output=/tmp/v.efi 2>&1 | tail; ls -l /tmp/v.efi; objdump -h /tmp/v.efi 2>/dev/null | head -40
rpm -q pd-mapper qrtr; modinfo -F description qcom_pd_mapper; which cryptsetup dislocker ntfs-3g; grep -m1 NTFS3_FS $M/config
echo END
