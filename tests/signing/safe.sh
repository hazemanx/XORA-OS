# Inside XORA: put this branch's rules in and check they say what we mean.
set -uo pipefail; BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
cp -r /w/system_files/usr/share/polkit-1/. /usr/share/polkit-1/; cp -r /w/system_files/usr/lib/firewalld/. /usr/lib/firewalld/; cp -r /w/system_files/usr/lib/sysctl.d/. /usr/lib/sysctl.d/
chmod 644 /usr/share/polkit-1/{rules.d,actions}/*
bash /w/build_files/86-safe.sh > /tmp/log 2>&1 && ok "the build step runs" || { bad "the build step"; tail -20 /tmp/log; }
firewall-offline-cmd --info-zone=XORA; firewall-offline-cmd --check-config && ok "firewall settings are valid" || bad "firewall settings"
firewall-offline-cmd --zone=XORA --list-ports | grep -q 1025 && bad "the big range is open" || ok "the big range of ports is closed"
useradd -m -G wheel boss 2> /dev/null; mkdir -p /run/dbus; dbus-daemon --system --fork 2> /dev/null; /usr/lib/polkit-1/polkitd --no-debug & sleep 3
ask() { runuser -u boss -- bash -c 'pkcheck --action-id "$0" --process $$ 2>&1; echo "rc $?"' "$1" | tr '\n' ' '; }
for a in org.projectatomic.rpmostree1.install-uninstall-packages org.projectatomic.rpmostree1.upgrade org.freedesktop.Flatpak.modify-repo org.fedoraproject.FirewallD1.config os.xora.update.install; do
  r="$(ask $a)"; echo "$a: $r"; grep -qE "rc [23]|auth_admin|uthorization requires|hallenge" <<< "$r" && ok "asks: $a" || bad "doesn't ask: $a"; done
exit $BAD
