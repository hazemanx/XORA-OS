#!/bin/bash
# The drive's password follows the sign-in password (see /usr/libexec/xora/drive-lock).
set -ouex pipefail
chmod 0755 /usr/libexec/xora/drive-lock /usr/lib/dracut/modules.d/95xora-drive/{module-setup.sh,xora-first-start}
install -d -m 0755 /usr/lib/dracut/dracut.conf.d
echo 'add_dracutmodules+=" xora-drive "' > /usr/lib/dracut/dracut.conf.d/50-xora-drive.conf
python3 - <<'PY'
import os, re
H = "/usr/libexec/xora/drive-lock"
def path(n):
    return next((p for p in (f"/etc/pam.d/{n}", f"/usr/lib/pam.d/{n}") if os.path.exists(p)), None)
# Setting a password: the welcome screens use chpasswd, a person in Terminal passwd.
# "include" would end the whole list at the first success, so ours would never run; "substack" comes back.
for n in ("chpasswd", "passwd"):
    p = path(n); s = open(p).read()
    s, k = re.subn(r"^(password\s+)include(\s+\S+)", r"\1substack\2", s, flags=re.M)
    assert re.search(r"^password\s+substack", s, re.M), f"{p} looks different:\n{s}"
    s = s.rstrip("\n") + f"\npassword    optional      pam_exec.so quiet expose_authtok {H} follow\n"
    open(p, "w").write(s); print(f"== {p}\n{s}")
# Signing in: catches a change made in Settings, which never shows the new password to PAM.
p = path("postlogin"); p = os.path.realpath(p); s = open(p).read()
s += f"auth        optional                   pam_exec.so quiet expose_authtok {H} signed-in\n"
open(p, "w").write(s); print(f"== {p}\n{s}")
PY
