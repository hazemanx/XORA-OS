#!/bin/bash
# run.sh OUTDIR IMAGE: what's in the image, the route in a container, then on a real enforcing system.
set -uo pipefail; mkdir -p "$1"; OUT="$(realpath "$1")"; I="$2"; A=$(uname -m); RC=0
sudo podman pull -q "$I"
echo "== 0. In the image"
sudo podman run --rm "$I" bash -c 'for f in /usr/libexec/openssh/sftp-server /usr/bin/bwrap /usr/bin/sshfs /usr/bin/fusermount3 /usr/bin/openssl; do if [[ -e $f ]]; then echo "yes   $f from $(rpm -qf --qf "%{NAME}" $f), $(stat -c %s $f) bytes"; else echo "FAIL  $f missing"; fi; done; python3 -c "import ssl,sys;print(sys.version.split()[0], ssl.OPENSSL_VERSION)"; systemctl is-enabled sshd; ss -ltnu 2>/dev/null | grep 53340; grep -rn "53340" /etc/services; for p in openssh-server bubblewrap fuse-sshfs fuse3; do echo "needed by, $p: $(rpm -q --whatrequires $p | head -4 | tr "\n" " ")"; done'
echo "== 1. In a container (speed: everything on one machine)"
sudo podman run --rm --privileged --device /dev/fuse --security-opt label=disable -v "$PWD/tests/shared-proof:/w:ro" "$I" bash -c 'useradd -m ana 2>/dev/null; chmod 666 /dev/fuse; exec setpriv --reuid=ana --regid=ana --init-groups env -u XDG_RUNTIME_DIR HOME=/home/ana bash /w/inside.sh container' || RC=1
echo "== 2. On a real XORA computer"
. tests/steady/vm.sh; SLOW=1; [[ $A == aarch64 ]] && SLOW=8
make_disk "$I"; power_on; wait_up $((60 * SLOW)) || { shot stuck; bad "it never started"; exit 1; }
vm 'getenforce; useradd -m ana; loginctl enable-linger ana; mkdir -p /var/tmp/w; semodule -DB; sleep 3'
tar -C tests/shared-proof -c . | vm 'tar -C /var/tmp/w -x; chmod -R a+rX /var/tmp/w'
vm "cd /; systemd-run --quiet --pipe --wait --collect -M ana@ --user env SIZE=$([[ $A == aarch64 ]] && echo 200 || echo 2000) bash /var/tmp/w/inside.sh computer" || RC=1
vm 'journalctl -b --no-pager | grep -iE "avc.*denied" | grep -E "sftp|bwrap|sshfs|fusermount|python3" | grep -vE "rlimitinh|siginh|noatsecure" | tail -15'
exit $RC
