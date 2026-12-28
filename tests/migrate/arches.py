#!/usr/bin/python3
"""Asks Flathub which kinds of computer each app in old-apps.json is made for,
and writes it into the list. Fails if an app isn't on Flathub any more."""
import json, sys, urllib.request
P = "system_files/usr/share/xora/old-apps.json"
d, gone = json.load(open(P)), []
for a in d["apps"]:
    if "flatpak" not in a:
        continue
    try:
        with urllib.request.urlopen(f"https://flathub.org/api/v2/summary/{a['flatpak']}", timeout=30) as r:
            a["arch"] = sorted(x for x in json.load(r)["arches"] if x in a.get("only", ("x86_64", "aarch64")))
    except Exception as e:
        gone.append(f"{a['flatpak']}: {e}")
json.dump(d, open(P, "w"), indent=0, ensure_ascii=False)
print("\n".join(f"ARCH {a['flatpak']} {' '.join(a.get('arch', ['?']))}" for a in d["apps"] if "flatpak" in a))
print("GONE", gone)
sys.exit(bool(gone))
