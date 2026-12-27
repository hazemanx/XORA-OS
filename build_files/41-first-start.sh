#!/bin/bash
# The welcome screens after installing (KDE's Plasma Setup): XORA's name and
# wallpaper instead of KDE's.
set -ouex pipefail

# Fedora's copy shows Fedora's wallpaper and "Welcome to Plasma Desktop", both
# written into the program. XORA's go in their place, at the same length.
# Listed in docs/kde-changes.md.
W=/usr/share/wallpapers/XORAset/contents/images
mkdir -p "${W}"
for s in 5120x2880 1440x2960; do ln -sf /usr/share/wallpapers/XORA/contents/images/3840x2400.png "${W}/${s}.png"; done
python3 - <<'PY'
import pathlib, sys
p = pathlib.Path("/usr/libexec/plasma-setup")
b = p.read_bytes()
hello = "Welcome to<br/><b>Plasma Desktop</b>"
changes = [
    (hello, "Welcome to<br/><b>XORA OS</b>".ljust(len(hello))),
    ("wallpapers/Default/contents/", "wallpapers/XORAset/contents/"),
    ("5120x2880.jxl", "5120x2880.png"),
    ("1440x2960.jxl", "1440x2960.png"),
]
for old, new in changes:
    assert len(old) == len(new)
    o, n = old.encode("utf-16-le"), new.encode("utf-16-le")
    print("first start:", old, "->", new.strip(), b.count(o), "places")
    if not b.count(o):
        # KDE or Fedora changed it: still a working screen, just not ours.
        print("WARNING: first start text not found:", old)
    b = b.replace(o, n)
p.write_bytes(b)
PY

# The "Dark Theme" page would swap XORA's look for KDE's plain light one.
find /usr/share -type d -path '*org.kde.plasmasetup.prepare' -prune -print -exec rm -rf {} +

# A plain check mark on the "Completed" page, where KDE's dragons are.
find /usr/share -name konqi-calling.png -print -exec cp /usr/share/xora/first-start.png {} \;
