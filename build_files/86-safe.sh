#!/bin/bash
# Closes what Fedora leaves open. The rules themselves are in system_files:
# polkit 05-xora-password.rules, firewalld zones/XORA.xml, sysctl 60-xora-safe.conf.
set -ouex pipefail
D="$(dirname "$0")"
# Installing an update yourself asks for the password. (Turned on, automatic ones don't.)
python3 - <<'PY'
import re
p = "/usr/share/polkit-1/actions/os.xora.update.policy"; s = open(p).read()
s, n = re.subn(r'(<action id="os\.xora\.update\.install">.*?<allow_active>)yes(</allow_active>)', r"\1auth_admin\2", s, count=1, flags=re.S)
assert n == 1, "the update permission looks different"
open(p, "w").write(s)
PY
test -f /usr/lib/firewalld/services/kdeconnect.xml
# (The settings XORA's other parts added to the old zone are in the new one.)
firewall-offline-cmd --set-default-zone=XORA
[[ "$(firewall-offline-cmd --get-default-zone)" == XORA ]]
# Guessing a password: after ten wrong ones in a row, a two-minute wait.
authselect enable-feature with-faillock
printf 'deny = 10\nunlock_time = 120\nfail_interval = 900\nsilent\n' > /etc/security/faillock.conf
grep -q pam_faillock /etc/pam.d/system-auth
bash "$D/parts/signing.sh"
