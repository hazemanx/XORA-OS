#!/bin/bash
# What the start-up screen can be made of, and how signing in by itself is set up.
rpm -qa | grep -i plymouth; ls /usr/lib64/plymouth /usr/share/plymouth/themes; dnf5 -q repoquery --installed plymouth-plugin-script; dnf5 -q repoquery plymouth-plugin-script 2>&1 | tail -3
cat /etc/plymouth/plymouthd.conf; cat /usr/lib/pam.d/plasmalogin-autologin /etc/pam.d/plasmalogin-autologin 2>/dev/null; cat /etc/plasmalogin.conf /usr/lib/plasmalogin/* 2>/dev/null | head -30; fc-list | grep -iE "manrope" | head -4; ls -l /usr/lib64/security/pam_systemd_loadkey.so; rpm -q systemd plasma-login-manager
