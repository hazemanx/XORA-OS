#!/bin/bash
# ARM only for now: take out what the base ships and XORA never uses.
# rpm -e refuses if anything else needs a package, so nothing gets broken;
# it's kept and noted instead. The image must be repacked afterwards
# (see .github/workflows/arm.yml), or the deleted files still take up space.
set -uo pipefail
[[ "$(uname -m)" == aarch64 ]] || exit 0

size() { du -xsm /usr | cut -f1; }
BEFORE="$(size)"
drop() { rpm -e "$@" && echo "removed: $*" || echo "KEPT (needed by something): $*"; }

drop plasma-workspace-wallpapers                         # XORA has its own
drop python3-boto3 python3-s3transfer python3-botocore   # Amazon cloud tools
drop akonadi-server-mysql mariadb-server mariadb-backup mariadb-cracklib-password-check \
     mariadb-gssapi-server                               # database for KDE's mail apps
drop akonadi-server                                      # (XORA's Mail is Thunderbird)
drop gdb gdb-headless                                    # in Developer Tools, on demand
drop cpp
# One at a time, so one that's needed doesn't keep the rest.
for p in mariadb mariadb-common git-core-doc f44-backgrounds-base docbook-style-xsl \
         netronome-firmware mrvlprestera-firmware mlxsw_spectrum-firmware qed-firmware \
         dpaa2-firmware liquidio-firmware; do       # database client, manuals, Fedora's wallpaper,
    rpm -q "$p" > /dev/null && drop "$p"             # and chips only found in server racks
done

# Package manuals for developers. Licenses stay, as they must.
find /usr/share/doc -type f ! -iname '*licen*' ! -iname '*copying*' ! -iname '*copyright*' \
    ! -iname '*notice*' ! -iname '*authors*' -delete
find /usr/share/doc -xtype l -delete; find /usr/share/doc -type d -empty -delete

echo "LIGHTER shared: ${BEFORE} MB -> $(size) MB"
