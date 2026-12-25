# XORA OS on ARM

Branch `arm`, started 2026-12-25 from `screenshots`. First target: Radxa ROCK 5B / 5B+ (RK3588).

Shared with the PC image, unchanged: widgets, top bar, Control Center, Capture,
shortcuts, Quick Look, Snap picker, Phone Sync, services, wallpaper, fonts.

Different on ARM:
- `Containerfile.arm`: base is the Atomic Desktops SIG's KDE image; Universal Blue's is Intel/AMD only.
- `build_files/00-arm-base.sh`: adds back Firefox, Toolbox and full ffmpeg. Does nothing on a PC.
- `light-mode`: knows ARM graphics chips. Before, it switched glass off on every one of them.
- `57-phone-link.sh`: ARM download for iPhone texts.
- `hardware/radxa/`: checks for RK3588 drivers; adds none.

To do:
- Android mirroring: scrcpy publishes no Linux ARM build; build from source.
- Clip needs a video encoder GPU Screen Recorder supports; stays hidden on ARM.
- Start-up firmware (UEFI) for the board, then real hardware: graphics, sound, Wi-Fi, sleep.
- Intel/AMD Windows apps: FEX + Wine as an add-on, not in the base.
