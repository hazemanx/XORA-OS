#!/bin/bash
# XORA OS image build. Runs inside the container build, once per product.
# HARDWARE picks the product folder in hardware/ (pc, mac-intel, ...).

set -ouex pipefail

HARDWARE="${HARDWARE:-pc}"

# Copy the contents of system_files/ of the git repo to /
cp -avf "/ctx/system_files"/. /

# Shared XORA layer: the same on every product.
for script in /ctx/[0-9][0-9]-*.sh; do
    echo "::group:: ${script}"
    bash "${script}"
    echo "::endgroup::"
done

# Hardware layer: only this product's folder is used.
if [[ ! -f "/ctx/hardware/${HARDWARE}/build.sh" ]]; then
    echo "Unknown hardware product: ${HARDWARE}"
    exit 1
fi
echo "::group:: hardware/${HARDWARE}"
HARDWARE="${HARDWARE}" bash "/ctx/hardware/${HARDWARE}/build.sh"
echo "::endgroup::"

# Record which product this image is, for the installer and Software Update.
mkdir -p /usr/share/xora
echo "${HARDWARE}" > /usr/share/xora/hardware

# Do the "system was updated" chores here, once, instead of on the computer
# at boot. ldconfig.service alone cost 4.7-5.2 s at start-up in testing.
# systemd runs these chores (library cache, hardware database, journal
# catalog) whenever /etc/.updated is missing or older than /usr; writing the
# stamp here, right after doing them, tells it they're already done. A new
# XORA image brings a new stamp along with its new cache.
ldconfig
systemd-hwdb update --usr || true
journalctl --update-catalog || true
NOW_NS="$(date +%s%N)"
for d in /etc /var; do
    printf '%s\n' "# This file was created by systemd-update-done. Its only" \
        "# purpose is to hold a timestamp of the time this directory" \
        "# was updated. See man:systemd-update-done.service(8)." \
        "TIMESTAMP_NSEC=${NOW_NS}" > "${d}/.updated"
    touch -d "@${NOW_NS:0:10}" "${d}/.updated"
done

# The password tool's lock file. If it isn't there, whichever tool makes the
# first account creates it with a general security label, the password tool is
# then refused, and the welcome screens make an account nobody can sign in to
# (seen on ARM, whose base doesn't have it; the PC base does). In the image, it
# gets its right label at install. tmpfiles.d/xora-accounts.conf looks after it.
[[ -e /etc/.pwd.lock ]] || install -m 0600 /dev/null /etc/.pwd.lock
