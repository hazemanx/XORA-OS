#!/bin/bash
# Default features install once on first boot (see features/catalog.json).
set -ouex pipefail
mkdir -p /usr/share/xora
python3 - <<'PY'
import json
c = json.load(open("/ctx/features/catalog.json"))
ids = [f["install"]["id"] for f in c["features"]
       if f["tier"] == "default" and f["install"]["type"] == "flatpak"]
open("/usr/share/xora/default-flatpaks.txt", "w").write("\n".join(ids) + "\n")
cp = "/usr/share/xora/features.json"
json.dump(c, open(cp, "w"), indent=2)
PY
systemctl enable xora-first-boot-apps.timer
# The app store's address is part of the system, so a first start without
# internet can't leave Get Apps with nowhere to look.
mkdir -p /etc/flatpak/remotes.d
curl -fsSL --retry 5 https://dl.flathub.org/repo/flathub.flatpakrepo -o /etc/flatpak/remotes.d/flathub.flatpakrepo
grep -q '^GPGKey=' /etc/flatpak/remotes.d/flathub.flatpakrepo
