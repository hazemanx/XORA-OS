# What a signed-in person can do without a password, and what's open. Only looks.
echo "== allowed without a password"; python3 - <<'P'
import glob, xml.etree.ElementTree as E
for f in sorted(glob.glob("/usr/share/polkit-1/actions/*.policy")):
    for a in E.parse(f).getroot().iter("action"):
        d = a.find("defaults"); v = d.findtext("allow_active", "") if d is not None else ""
        if v == "yes": print(a.get("id"))
P
echo "== rules"; for f in /usr/share/polkit-1/rules.d/* /etc/polkit-1/rules.d/*; do echo "--- $f"; grep -vE '^\s*(//|\*|/\*)' "$f" | grep -v '^\s*$' | head -45; done
echo "== sudo"; cat /etc/sudoers /etc/sudoers.d/* 2>/dev/null | grep -vE '^\s*(#|$)'
echo "== firewall"; grep -i ^DefaultZone /etc/firewalld/firewalld.conf; for z in $(grep -i ^DefaultZone /etc/firewalld/firewalld.conf | cut -d= -f2) ; do cat /usr/lib/firewalld/zones/$z.xml /etc/firewalld/zones/$z.xml 2>/dev/null; done
echo "== selinux"; grep ^SELINUX= /etc/selinux/config
echo "== services on"; systemctl list-unit-files --state=enabled --no-legend | awk '{print $1}' | tr '\n' ' '
echo; echo "== ssh"; rpm -q openssh-server; systemctl is-enabled sshd
echo "== setuid"; find /usr -xdev -perm -4000 -type f | sort | tr '\n' ' '
echo; echo "== kernel"; grep -hE "^(CONFIG_SECURITY_LOCKDOWN|CONFIG_MODULE_SIG|CONFIG_SECURITY_LANDLOCK|CONFIG_INIT_ON_ALLOC|CONFIG_RANDSTRUCT)" /usr/lib/modules/*/config; cat /usr/lib/sysctl.d/* /etc/sysctl.d/* 2>/dev/null | grep -vE '^\s*(#|;|$)' | sort -u | grep -E "kernel\.|fs\.|bpf"
echo "== faillock / password rules"; authselect current 2>/dev/null; grep -vE '^\s*(#|$)' /etc/security/faillock.conf /etc/security/pwquality.conf; grep -h faillock /etc/pam.d/system-auth /etc/authselect/system-auth 2>/dev/null
echo "== seal"; cat /usr/lib/ostree/prepare-root.conf /etc/ostree/prepare-root.conf 2>/dev/null; rpm -q usbguard tpm2-tools clevis libsecret kwallet
echo "== app permissions"; flatpak override --show 2>/dev/null; cat /etc/containers/policy.json
