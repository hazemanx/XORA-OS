#!/bin/bash
# Facts about how signing in is put together, for working on the lock.
for f in /etc/pam.d/plasmalogin* /usr/lib/pam.d/plasmalogin* /etc/pam.d/kde* /usr/lib/pam.d/kde* /etc/pam.d/password-auth; do [[ -e "$f" ]] && { echo "== $f"; cat "$f"; }; done
grep -E "plasmalogin|plasma-login" /etc/selinux/targeted/contexts/files/file_contexts* | head
rpm -q setools-console selinux-policy-targeted plasma-login-manager pam
