ls -l /usr/lib/modules/*/ | awk '$5>1e6{print int($5/1e6),$9}'
for p in python3-botocore mariadb-server akonadi-server cpp gdb-headless vlc-libs qcom-firmware nvidia-gpu-firmware amd-gpu-firmware intel-gpu-firmware plasma-workspace-wallpapers unicode-ucd cldr-emoji-annotation docbook-style-xsl lpcnetfreedv samba-client-libs qt6-qtwebengine; do
 echo "### $p <- $(rpm -q --whatrequires "$p" 2>/dev/null | tr '\n' ' ')"
 dnf5 remove --assumeno "$p" 2>/dev/null | grep -E '^ [A-Za-z]|freed' | awk '{print "   ",$1,$(NF-1),$NF}' | head -28
done
du -xsm /usr/share/wallpapers/* | sort -rn | head; rpm -qf /usr/share/wallpapers/Next; du -xsm /usr/share/doc /usr/share/help /usr/share/gtk-doc 2>/dev/null
