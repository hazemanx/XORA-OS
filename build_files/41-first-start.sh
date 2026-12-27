#!/bin/bash
# The welcome screens after installing (KDE's Plasma Setup): XORA's name and
# wallpaper instead of KDE's.
set -ouex pipefail

# It always shows KDE's "Next" wallpaper; put XORA's in its place, and drop
# the other sizes, which nothing here uses.
N=/usr/share/wallpapers/Next/contents
if [[ -d "${N}" ]]; then
    for d in images images_dark; do
        [[ -d "${N}/${d}" ]] || continue
        find "${N}/${d}" -type f -delete
        for s in 5120x2880 1440x2960; do ln -s /usr/share/wallpapers/XORA/contents/images/3840x2400.png "${N}/${d}/${s}.png"; done
    done
fi

# "Welcome to Plasma Desktop" is written into the program; XORA's name takes
# its place, padded to the same length. Listed in docs/kde-changes.md.
python3 - <<'PY'
import pathlib
old = b"Welcome to<br/><b>Plasma Desktop</b>"
new = b"Welcome to<br/><b>XORA OS</b>".ljust(len(old))
hits = 0
for root in ("/usr/lib64/qt6/qml/org/kde/plasmasetup", "/usr/libexec", "/usr/bin", "/usr/lib64/plasma-setup"):
    r = pathlib.Path(root)
    for p in (r.rglob("*") if r.is_dir() else []):
        if not p.is_file() or p.is_symlink() or p.stat().st_size > 50e6:
            continue
        b = p.read_bytes()
        if old in b:
            p.write_bytes(b.replace(old, new)); hits += b.count(old); print("welcome text:", p)
print("welcome text changed in", hits, "places") if hits else print("WARNING: welcome text not found")
PY

# The "Dark Theme" page would swap XORA's look for KDE's plain light one.
find /usr/share -type d -path '*org.kde.plasmasetup.prepare' -prune -print -exec rm -rf {} +
