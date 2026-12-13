#!/bin/bash
# Power: one small service instead of two.
# Fedora's default (tuned + tuned-ppd) runs two services, and on newer laptops
# was measured slower and less efficient than power-profiles-daemon, which
# KDE's battery menu talks to directly.

set -ouex pipefail

dnf5 -y swap tuned-ppd power-profiles-daemon
dnf5 -y remove tuned || true
systemctl enable power-profiles-daemon.service

# Sleep: lid closed means sleep, on battery or plugged in; a docked laptop
# with an external screen stays awake. (Saving memory to disk, hibernate, is
# blocked by Secure Boot on Fedora kernels, so XORA uses normal sleep.)
mkdir -p /usr/lib/systemd/logind.conf.d
cat > /usr/lib/systemd/logind.conf.d/50-xora.conf <<'CONF'
[Login]
HandleLidSwitch=suspend
HandleLidSwitchExternalPower=suspend
HandleLidSwitchDocked=ignore
CONF
