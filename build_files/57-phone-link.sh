#!/bin/bash
# Phone Link: the computer and the phone trust each other once, like a car,
# then the phone's notifications, texts and screen come to the computer.
# Nothing here runs until a phone is paired or a button is pressed.
#
#   iPhone notifications  ancs-client (MIT, codeberg.org/chf/ancs-client),
#                         built from source (plugin stage). The same Bluetooth service
#                         smartwatches use; pairing shows a PIN on both sides.
#   iPhone texts/contacts imsg (MIT, github.com/gnufood/imsg), release binary.
#                         Bluetooth MAP/PBAP, the profiles cars use for texts.
#   iPhone mirroring      UxPlay (GPL-3.0, github.com/FDH2/UxPlay), Fedora
#                         package, unchanged. AirPlay screen mirroring, view-only.
#   Android mirroring     scrcpy (Apache-2.0, github.com/Genymobile/scrcpy),
#                         official static build with its own adb. Full control.
#   Android notifications, texts, files: Phone (KDE Connect), already in the base.
#
# Each piece is optional: if one can't be fetched, the build goes on and the
# Phone menu hides what's missing. /usr/share/xora/phone-link.txt lists what
# made it in.
set -uo pipefail

REPORT=/usr/share/xora/phone-link.txt
mkdir -p /usr/share/xora /usr/lib/xora
: > "${REPORT}"
note() { echo "$*" | tee -a "${REPORT}"; }
TMP="$(mktemp -d)"

fetch() { # url sha256 out
    curl -sSfL --retry 8 --retry-all-errors -o "$3" "$1" && echo "$2  $3" | sha256sum -c --quiet -
}

# --- imsg (iPhone texts and contacts) ---------------------------------------
IMSG_VER=v0.5.0
# Checksums are pinned per processor type.
ARCH="$(uname -m)"
case "${ARCH}" in
    x86_64)  IMSG_SHA=9811d73ac6387e4d8fe145b99746e37dac614d7e350d1bc973ee3dd4cd075208 ;;
    aarch64) IMSG_SHA=ac0cf4c6621aab0a02c62c51d1881aef3f3e57c6d7c73b073479db1b820951ba ;;
    *)       IMSG_SHA=none ;;
esac
if fetch "https://github.com/gnufood/imsg/releases/download/${IMSG_VER}/imsg-${ARCH}-unknown-linux-gnu.tar.xz" \
         "${IMSG_SHA}" "${TMP}/imsg.tar.xz" &&
   tar -xJf "${TMP}/imsg.tar.xz" -C "${TMP}"; then
    install -D -m 0755 "${TMP}/imsg-${ARCH}-unknown-linux-gnu/imsg" /usr/lib/xora/bin/imsg
    install -D -m 0644 "${TMP}/imsg-${ARCH}-unknown-linux-gnu/LICENSE" /usr/share/licenses/xora-phone-link/imsg-LICENSE
    note "imsg ${IMSG_VER}: yes"
else
    note "imsg: no (download failed)"
fi

# --- scrcpy (Android mirroring) ---------------------------------------------
SCRCPY_VER=v5.1
case "${ARCH}" in
    x86_64)  SCRCPY_SHA=2baf9aa7ce484f23fea9acde48dc9d339a271c04ba36df301a6741ffa96e769e ;;
    *)       SCRCPY_SHA=none ;;
esac
if [[ "${ARCH}" == aarch64 && -x /usr/lib/xora/scrcpy/scrcpy ]]; then
    # Built from the same release in its own stage (scrcpy/build.sh); adb and
    # the window library come from Fedora.
    dnf5 -y install --setopt=install_weak_deps=False SDL3 android-tools libusb1
    ln -sf /usr/bin/adb /usr/lib/xora/scrcpy/adb
    note "scrcpy ${SCRCPY_VER}: yes (built for ARM)"
elif fetch "https://github.com/Genymobile/scrcpy/releases/download/${SCRCPY_VER}/scrcpy-linux-${ARCH}-${SCRCPY_VER}.tar.gz" \
         "${SCRCPY_SHA}" "${TMP}/scrcpy.tar.gz" &&
   tar -xzf "${TMP}/scrcpy.tar.gz" -C "${TMP}"; then
    rm -rf /usr/lib/xora/scrcpy
    cp -r "${TMP}/scrcpy-linux-${ARCH}-${SCRCPY_VER}" /usr/lib/xora/scrcpy
    install -D -m 0644 /usr/lib/xora/scrcpy/LICENSE /usr/share/licenses/xora-phone-link/scrcpy-LICENSE
    note "scrcpy ${SCRCPY_VER}: yes"
else
    note "scrcpy: no (download failed)"
fi

# --- UxPlay (iPhone mirroring) and ancs-client (iPhone notifications) -------
# Installed from Fedora / Copr without upgrading anything already in the image.
dnf5 -y install --setopt=install_weak_deps=False --skip-unavailable uxplay \
    gstreamer1-plugins-bad-free gstreamer1-plugin-openh264
if command -v uxplay > /dev/null; then note "uxplay: yes ($(rpm -q uxplay))"; else note "uxplay: no"; fi

# ancs-client is built from source in the plugin stage (kwin-effects/build.sh)
# and lands in /usr/bin. It gets a user service here that nothing starts
# until an iPhone is paired (/usr/libexec/xora/phone).
if [[ -x /usr/bin/ancs-client ]]; then
    install -d /usr/lib/systemd/user
    cat > /usr/lib/systemd/user/ancs-client.service <<'UNIT'
[Unit]
Description=iPhone notifications on this computer (ancs-client)
After=graphical-session.target

[Service]
ExecStart=/usr/bin/ancs-client run
Restart=on-failure
RestartSec=10

[Install]
WantedBy=default.target
UNIT
    note "ancs-client: yes ($(/usr/bin/ancs-client --version 2>/dev/null | head -1))"
else
    note "ancs-client: no (not built)"
fi
# It would start at every sign-in for everyone; XORA starts it only once an
# iPhone is paired (/usr/libexec/xora/phone).
systemctl --global disable ancs-client.service 2>/dev/null || true
rm -f /usr/lib/systemd/user/default.target.wants/ancs-client.service \
      /etc/systemd/user/default.target.wants/ancs-client.service

# AirPlay mirroring announces itself through the network-discovery service,
# which XORA keeps off.
# (Started and stopped by /usr/libexec/xora/phone around mirroring; a rule
# in /usr/share/polkit-1/rules.d lets the signed-in user do just that.)
note "network discovery: started only while mirroring"

# AirPlay needs a few network ports open, only while mirroring is on (UxPlay
# runs only then). Ports fixed with -p so the firewall rule can be exact.
if command -v firewall-offline-cmd > /dev/null; then
    mkdir -p /usr/lib/firewalld/services
    cat > /usr/lib/firewalld/services/xora-mirror.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<service>
  <short>XORA Mirror</short>
  <description>Show an iPhone's screen on this computer (AirPlay, UxPlay).</description>
  <port protocol="tcp" port="7100"/>
  <port protocol="tcp" port="7000"/>
  <port protocol="tcp" port="7001"/>
  <port protocol="udp" port="6000"/>
  <port protocol="udp" port="6001"/>
  <port protocol="udp" port="7011"/>
</service>
XML
    firewall-offline-cmd --add-service=xora-mirror > /dev/null 2>&1 &&
        note "firewall: AirPlay ports open" || note "firewall: not changed"
fi

rm -rf "${TMP}"
echo "== Phone Link =="; cat "${REPORT}"
exit 0
