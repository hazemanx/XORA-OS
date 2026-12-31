#!/bin/bash
# Lighter background: turn off services most XORA machines never use.
# Each one can still be switched back on.

set -ouex pipefail

# Printing: the print service now starts only when something prints
# (cups.socket stays on), instead of running all the time.
systemctl disable cups.service || true
# Disabling cups.service also disables its socket (they're installed together),
# which turned printing off entirely. Turn the socket back on: it starts the
# print service when something prints. (Not cups.path: on Fedora it starts
# the print service at every boot.)
systemctl enable cups.socket || true

# Cellular modems: almost no laptop or desktop has one.
systemctl disable ModemManager.service || true

# Network discovery (Bonjour-style). Phone pairing does not need it.
systemctl disable avahi-daemon.service avahi-daemon.socket || true

# Rebuilding the manual-page index cost 12.6 seconds at boot.
# Manual pages still open in Terminal (man finds them without the index);
# only searching them by keyword needs it.
systemctl mask fedora-atomic-desktop-mandb-update.service || true

# Enterprise network logins (Kerberos): not used on personal computers.
systemctl disable sssd-kcm.service sssd-kcm.socket || true
# gssproxy is started on demand by other parts of the system, so mask it.
systemctl mask gssproxy.service || true

# Hardware-error logging daemon: the kernel already records these in the system log.
systemctl disable mcelog.service || true

# Portable home folders (systemd-homed): XORA uses regular user folders.
systemctl disable systemd-homed.service systemd-homed-activate.service || true

# App store catalog refresh at start-up: sat on the start-up path for about
# 6 s in testing. The store refreshes its catalog itself when it's opened.
systemctl disable fedora-atomic-desktop-appstream-cache-refresh.service \
    fedora-atomic-desktop-appstream-cache-refresh.timer 2>/dev/null || true
systemctl mask fedora-atomic-desktop-appstream-cache-refresh.service || true

# Phone Sync: a 15-minute timer that does nothing unless a paired phone is
# nearby (and charging, by default). No always-running service.
systemctl --global enable xora-phone-sync.timer

# Updates only happen when the user says so (Software Update). The base images
# ship timers that install by themselves; mask them, because first boot turns
# merely disabled ones back on. bootc's own timer would even restart the
# computer. XORA's automatic timer stays off until it's ticked in Software
# Update, which asks for the password.
systemctl mask rpm-ostreed-automatic.timer flatpak-system-update.timer \
    bootc-fetch-apply-updates.timer
systemctl --global mask flatpak-user-update.timer
systemctl disable xora-update-auto.timer 2>/dev/null || true
# Once a day: look for updates and say so. Hourly: is the backup drive here?
# Both finish in seconds and leave nothing running.
systemctl --global enable xora-update-check.timer xora-backup.timer
# After a freeze or a bad update (see /usr/libexec/xora/steady): a moment at
# start-up and shutdown, nothing in between.
systemctl enable xora-steady.service xora-trial.service
systemctl --global enable xora-steady-notice.service
