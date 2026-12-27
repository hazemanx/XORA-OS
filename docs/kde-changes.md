# Changes to KDE's own files

KDE's code stays KDE's. This lists every KDE file XORA alters in the image, and
the script that does it (these changes stay open source).

| File | Change | Script |
|---|---|---|
| Plasma Setup's prepareutil plugin | "Plasma Desktop" in the welcome text reads "XORA OS" | `build_files/41-first-start.sh` |
| `/usr/share/wallpapers/Next` | shows XORA's wallpaper (Plasma Setup always uses this one) | `build_files/41-first-start.sh` |
| Plasma Setup's "Dark Theme" page | removed: it would replace XORA's look | `build_files/41-first-start.sh` |
| App names and descriptions (`.desktop` files) | plain names: Files, Settings, App Store... | `build_files/55-plain-words.sh` |
