#!/usr/bin/bash
# The very first start of a locked XORA computer, before there is a password:
# hands the installer's one-time key to the unlocking step.
check() { return 0; }
depends() { echo systemd crypt; }
install() {
    inst_multiple mount umount cat mkdir chmod sleep
    inst_script "$moddir/xora-first-start" /usr/libexec/xora-first-start
    inst_simple "$moddir/xora-first-start.service" "$systemdsystemunitdir/xora-first-start.service"
    $SYSTEMCTL -q --root "$initdir" add-wants cryptsetup-pre.target xora-first-start.service
}
installkernel() { hostonly='' instmods ext4; }
