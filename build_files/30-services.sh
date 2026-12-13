#!/bin/bash
# Lighter background: turn off services most XORA machines never use.
# Each one can still be switched back on.

set -ouex pipefail

# Printing: the print service now starts only when something prints
# (cups.socket stays on), instead of running all the time.
systemctl disable cups.service || true

# Cellular modems: almost no laptop or desktop has one.
systemctl disable ModemManager.service || true

# Network discovery (Bonjour-style). Phone pairing does not need it.
systemctl disable avahi-daemon.service avahi-daemon.socket || true

# Rebuilding the manual-page index cost 12.6 seconds at boot.
# XORA is terminal-free, so nobody reads man pages on it.
systemctl mask fedora-atomic-desktop-mandb-update.service || true
