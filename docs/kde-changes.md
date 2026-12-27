# Changes to KDE's own files

KDE's code stays KDE's. This lists every KDE file XORA alters in the image, and
the script that does it (these changes stay open source).

| File | Change | Script |
|---|---|---|
| `/usr/libexec/plasma-setup` | "Plasma Desktop" in the welcome text reads "XORA OS", and it looks for its wallpaper in `XORAset` | `build_files/41-first-start.sh` |
| `/usr/share/wallpapers/XORAset` | XORA's wallpaper under the file names Plasma Setup asks for | `build_files/41-first-start.sh` |
| Plasma Setup's "Dark Theme" page | removed: it would replace XORA's look | `build_files/41-first-start.sh` |
| `konqi-calling.png` in Plasma Setup | a plain check mark in XORA's purple | `build_files/41-first-start.sh` |
| App names and descriptions (`.desktop` files) | plain names: Files, Settings, App Store... | `build_files/55-plain-words.sh` |
