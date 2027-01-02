#!/bin/bash
# The drive's password follows the sign-in password (see /usr/libexec/xora/drive-lock).
set -ouex pipefail
chmod 0755 /usr/bin/xorapass /usr/libexec/xora/drive{,-lock} /usr/lib/dracut/modules.d/95xora-drive/{module-setup.sh,xora-first-start}
install -d -m 0755 /usr/lib/dracut/dracut.conf.d
echo 'add_dracutmodules+=" xora-drive "' > /usr/lib/dracut/dracut.conf.d/50-xora-drive.conf
python3 - <<'PY'
import os, re
H = "/usr/libexec/xora/drive-lock"
def path(n):
    return next((p for p in (f"/etc/pam.d/{n}", f"/usr/lib/pam.d/{n}") if os.path.exists(p)), None)
# The welcome screens run chpasswd, which doesn't go through PAM here. They look it
# up by name, so they get XORA's own, with a name of the same length.
import glob
done = 0
for p in glob.glob("/usr/lib*/**/plasma-setup-auth-helper", recursive=True) + glob.glob("/usr/libexec/**/plasma-setup-auth-helper", recursive=True):
    if os.path.islink(p): continue
    b = open(p, "rb").read(); o, n = ("chpasswd".encode("utf-16-le"), "xorapass".encode("utf-16-le"))
    done += b.count(o); open(p, "wb").write(b.replace(o, n)); print("welcome screens:", p, b.count(o))
assert done, "the welcome screens set passwords some other way now"
# A person in Terminal uses passwd. "include" would end the whole list at the first
# success, so ours would never run; "substack" comes back.
for n in ("passwd",):
    p = path(n); s = open(p).read()
    s, k = re.subn(r"^(password\s+)include(\s+\S+)", r"\1substack\2", s, flags=re.M)
    assert re.search(r"^password\s+substack", s, re.M), f"{p} looks different:\n{s}"
    s = s.rstrip("\n") + f"\npassword    optional      pam_exec.so quiet expose_authtok {H} follow\n"
    open(p, "w").write(s); print(f"== {p}\n{s}")
# Signing in: catches a change made in Settings, which never shows the new password to PAM.
# In each sign-in's own file: "postlogin", which they share, is written again
# on the computer itself and would lose it.
for n in ("plasmalogin", "login"):
    p = path(n); s = open(p).read()
    s, k = re.subn(r"^(auth\s+include\s+postlogin.*)$", rf"\1\nauth        optional      pam_exec.so quiet expose_authtok {H} signed-in", s, flags=re.M)
    assert k == 1, f"{p} looks different:\n{s}"
    open(p, "w").write(s); print(f"== {p}\n{s}")
# One password: whoever opened the drive is signed in, and their saved passwords open too.
p = path("plasmalogin-autologin"); s = open(p).read()
s, k = re.subn(r"^(auth\s+include\s+postlogin.*)$", r"auth        optional      pam_systemd_loadkey.so\n-auth       optional      pam_kwallet5.so\n\1", s, flags=re.M)
assert k == 1, f"{p} looks different:\n{s}"
open(p, "w").write(s); print(f"== {p}\n{s}")
PY
systemctl enable xora-sign-in.service
# XORA's own start-up screen (build_files/start-screen draws its pictures).
dnf5 -y install --setopt=install_weak_deps=False plymouth-plugin-script
plymouth-set-default-theme xora
[[ "$(plymouth-set-default-theme)" == xora ]]
# One narrow permission, see the file. -n: nothing is running here to load it into.
semodule -n -i "$(dirname "$0")/parts/xora-drive.cil"
semodule -l | grep -x xora-drive
matchpathcon /usr/libexec/xora/drive-lock | grep xora_drive_exec_t
