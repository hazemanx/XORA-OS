#!/bin/bash
# Nearby: the few network ports it answers on. Nothing listens on them unless
# Nearby is open (or the user chose to stay visible).
set -ouex pipefail
if command -v firewall-offline-cmd > /dev/null; then
    mkdir -p /usr/lib/firewalld/services
    cat > /usr/lib/firewalld/services/xora-nearby.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<service>
  <short>XORA Nearby</short>
  <description>Send and receive files with people on the same network.</description>
  <port protocol="tcp" port="53317-53323"/>
  <port protocol="udp" port="53317"/>
  <port protocol="udp" port="5353"/>
</service>
XML
    firewall-offline-cmd --add-service=xora-nearby
fi
[[ -x /usr/libexec/xora/xora-quickshare ]] || echo "WARNING: Quick Share part missing"
