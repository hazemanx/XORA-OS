#!/bin/bash
# Phone Link: the computer and the phone trust each other once, like a car,
# then the phone's notifications, texts and screen come to the computer.
# Nothing here runs until a phone is paired or a button is pressed.
#
#   iPhone notifications  ancs-client (MIT, codeberg.org/chf/ancs-client),
#                         Fedora Copr build. The same Bluetooth service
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
    curl -sSfL --retry 3 -o "$3" "$1" && echo "$2  $3" | sha256sum -c --quiet -
}

# --- imsg (iPhone texts and contacts) ---------------------------------------
IMSG_VER=v0.5.0
IMSG_SHA=9811d73ac6387e4d8fe145b99746e37dac614d7e350d1bc973ee3dd4cd075208
if fetch "https://github.com/gnufood/imsg/releases/download/${IMSG_VER}/imsg-x86_64-unknown-linux-gnu.tar.xz" \
         "${IMSG_SHA}" "${TMP}/imsg.tar.xz" &&
   tar -xJf "${TMP}/imsg.tar.xz" -C "${TMP}"; then
    install -D -m 0755 "${TMP}/imsg-x86_64-unknown-linux-gnu/imsg" /usr/lib/xora/bin/imsg
    install -D -m 0644 "${TMP}/imsg-x86_64-unknown-linux-gnu/LICENSE" /usr/share/licenses/xora-phone-link/imsg-LICENSE
    note "imsg ${IMSG_VER}: yes"
else
    note "imsg: no (download failed)"
fi

# --- scrcpy (Android mirroring) ---------------------------------------------
SCRCPY_VER=v5.1
SCRCPY_SHA=2baf9aa7ce484f23fea9acde48dc9d339a271c04ba36df301a6741ffa96e769e
if fetch "https://github.com/Genymobile/scrcpy/releases/download/${SCRCPY_VER}/scrcpy-linux-x86_64-${SCRCPY_VER}.tar.gz" \
         "${SCRCPY_SHA}" "${TMP}/scrcpy.tar.gz" &&
   tar -xzf "${TMP}/scrcpy.tar.gz" -C "${TMP}"; then
    rm -rf /usr/lib/xora/scrcpy
    cp -r "${TMP}/scrcpy-linux-x86_64-${SCRCPY_VER}" /usr/lib/xora/scrcpy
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

# The Copr project may not have a build for this Fedora yet; a build for the
# release before works too (a self-contained program, no shared libraries
# beyond the basics).
COPR_REPO=/etc/yum.repos.d/_copr-ancs-client.repo
FV="$(rpm -E %fedora)"
for chroot in "fedora-${FV}" "fedora-$((FV - 1))"; do
    if curl -sSfL -o "${COPR_REPO}" \
        "https://copr.fedorainfracloud.org/coprs/krischan/ancs-client/repo/${chroot}/krischan-ancs-client-${chroot}.repo"; then
        sed -i "s/\$releasever/${chroot#fedora-}/g" "${COPR_REPO}"
        note "ancs-client source: Copr ${chroot}"
        break
    fi
    rm -f "${COPR_REPO}"
done
if dnf5 -y install --setopt=install_weak_deps=False ancs-client; then
    note "ancs-client: yes ($(rpm -q ancs-client))"
else
    note "ancs-client: no"
fi
dnf5 -y copr remove krischan/ancs-client 2>/dev/null || dnf5 -y copr disable krischan/ancs-client 2>/dev/null || true
rm -f /etc/yum.repos.d/*ancs-client*.repo "${COPR_REPO}"
# It would start at every sign-in for everyone; XORA starts it only once an
# iPhone is paired (/usr/libexec/xora/phone).
systemctl --global disable ancs-client.service 2>/dev/null || true
rm -f /usr/lib/systemd/user/default.target.wants/ancs-client.service \
      /etc/systemd/user/default.target.wants/ancs-client.service

# AirPlay mirroring announces itself through the network-discovery service,
# which XORA keeps off. Its socket is turned back on, so the service starts
# the moment mirroring asks for it and not before.
systemctl enable avahi-daemon.socket && note "network discovery: on demand"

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
