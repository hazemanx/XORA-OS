#!/bin/bash
# XORA only takes updates that XORA signed. Two keys count: the one the builds
# use, and a spare that's kept offline, so losing one never strands a computer.
# Until the keys are in build_files/keys/ this does nothing.
set -ouex pipefail
K="$(dirname "$0")/../keys"; D=/usr/lib/pki/xora
if [[ ! -s "$K/xora.pub" || ! -s "$K/xora-spare.pub" ]]; then echo "WARNING: updates aren't signed yet"; exit 0; fi
install -D -m 0644 -t "$D" "$K/xora.pub" "$K/xora-spare.pub"
python3 - "$D" <<'PY'
import json, os, sys
p = "/etc/containers/policy.json"
if not os.path.exists(p):
    p0 = "/usr/share/containers/policy.json"; s = json.load(open(p0))
else:
    s = json.load(open(p))
s.setdefault("transports", {}).setdefault("docker", {})["ghcr.io/hazemanx"] = [{
    "type": "sigstoreSigned", "keyPaths": [f"{sys.argv[1]}/xora.pub", f"{sys.argv[1]}/xora-spare.pub"],
    "signedIdentity": {"type": "matchRepository"}}]
json.dump(s, open(p, "w"), indent=2); os.chmod(p, 0o644)
os.makedirs("/etc/containers/registries.d", exist_ok=True)
with open("/etc/containers/registries.d/xora.yaml", "w") as f:
    f.write("docker:\n  ghcr.io/hazemanx:\n    use-sigstore-attachments: true\n")
PY
