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

- `build_files/scrcpy/`: Android mirroring, built from the pinned release (2026-12-26); starts, not yet tried with a phone.

To do:
- Publish the ARM image somewhere: Software Update has nothing to look at until then.
- Clip needs a video encoder GPU Screen Recorder supports; stays hidden on ARM.
- Start-up firmware (UEFI) for the board, then real hardware: graphics, sound, Wi-Fi, sleep.
- Intel/AMD Windows apps: FEX + Wine as an add-on, not in the base.

## Size and memory (measured 2026-12-25, virtual ARM computer, emulated)
| | Result | Ceiling |
|---|---|---|
| Files in the image | 6.9 GB -> 5.6 GB after trimming | |
| Installed system (disk compressed) | 4.3 GB | 4.7 GB, build fails over it |
| First-start apps (Office, Mail, Nearby Share) | about 3.6 GB more | counted apart |
| Whole-disk image, compressed | 2.5 GB | |
| Idle memory | 1.7 GB (PC: 1.26 GB) | none yet |

Compression comes from how the disk is set up in `tests/arm-boot.sh`; the
flashable image must be made the same way.

Next:
- (fixed 2026-12-25) `bootloader-update.service` failed because repacking dropped the version label.
- Memory: plasmashell and kwin are the two big ones. Re-measure on a real graphics chip.
- Languages: about 0.8 GB of files before compression, could become a download.
