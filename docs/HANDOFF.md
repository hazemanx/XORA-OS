# XORA OS: where we left off

> Read this first in a new session, together with the full plan (Tech Wave
> project doc `claude/xora-os-plan.md`). Last updated: 2026-12-19 (after run 35).

## Where the work lives
- Repo: `hazemanx/xora-os`. All current work is on the branch **`screenshots`**
  (latest commit 2f400d7). `main` does not have it yet; a pull request to main
  has been offered, not requested. Don't push to main without asking.
- Test runs: GitHub Actions workflow "Screenshots and speed check" builds the
  PC image (`ghcr.io/hazemanx/xora-os-pc:test-screenshots`), boots it in QEMU,
  signs in, takes screenshots, runs a pointer test drive (`tests/tour.txt`),
  measures the budget, and publishes everything to the `ci-logs` branch under
  `screenshots/` (budget.txt, health.txt, metrics.txt, shots, tour/).
- Focus: PC build only (`xora-os-pc`). The Mac build comes after the PC one is solid.

## State of the last run (run 35, 2026-12-19): all checks pass
Desktop healthy; Clock and Now Playing cards work; Save As converts real files.

| Measure | Result | Ceiling |
|---|---|---|
| Idle memory | 1,234 MB | 1,325 MB |
| Idle CPU | 0.29% | 1% |
| Boot | 12.1 s (faster of two starts; first start 15.2 s) | 13 s |
| Services | 22 | 23 |
| Disk | 7.6 GB | 8.5 GB |
| Wake-ups/s | 156 | 200 (tighten after 5 runs) |

## Done recently
- **Save As and Send to Phone As** (right-click in Files): photos to JPEG, PNG,
  PDF or several into One PDF; videos to a smaller 1080p H.264 MP4; music to
  MP3, or FLAC from lossless files; PDFs to plain text; with the Office add-on
  (LibreOffice), documents to PDF, Word or text. Each entry shows only for file
  types it makes sense for and only if its tool is installed. Copies land next
  to the original ("Trip 2.pdf" if taken). Script: /usr/libexec/xora/convert-as;
  menu entries: /usr/share/kio/servicemenus/xora-*.desktop. Added ImageMagick
  and poppler-utils (the base already has ffmpeg with H.264). Test drive checks
  every conversion and photographs the menu (tests/save-as.txt).
- Boot back under the ceiling: update chores (ldconfig, hardware database,
  journal catalog) done at build with /etc/.updated stamped; app-store catalog
  refresh taken off start-up (it held start-up 6.4 s).
- Glass-off-on-battery removed at T's call.
- Earlier: widget rules, `org.xora.ui`, Clock and Now Playing cards; fix for the
  black login screen (plugins built against newer KDE libraries); wake-ups check;
  boot judged on the faster of two starts.

## Next up (priority order: see claude/xora-os-next-phase.md)
1. ~~Clean-up~~ done. 2. ~~Send menu with Save as~~ done (sending to devices
   other than the paired phone comes with XORA Nearby).
3. Office essentials check: Office files, Teams/Zoom/Slack with screen sharing,
   Outlook/Exchange, printers and scanners, docks and monitors, VPN, company Wi-Fi.
4. Device sync (free up phone space, then the personal server).
5. XORA Nearby. 6. Handoff. 7. Dock magnification (setting, off by default).
8. Design phase. Noted for design: the Files right-click menu still has KDE
   items (Activities, Assign Tags, Compress) to trim or rename.

## Ideas discussed, not started (T said don't build yet)
- **Power, the Apple way (invisible, look never changes):** App Nap (throttle
  then freeze hidden apps with systemd), timer coalescing (timer slack),
  chores only when plugged in and idle (indexing, updates), services started
  on demand, hardware video decoding in the browser (Linux's biggest gap vs
  Windows), display refresh drops when static, own single-process shell later.
- **Driver tuning** comes with the hardware prototype (AMD/Intel only;
  Chinese ODM; start with a mini PC; Intel or MediaTek Wi-Fi; BIOS/EC access).
- **Phone sync, iTunes done right (core of XORA Hub):** plug in or pair over
  Wi-Fi, "Trust this computer" confirmed with the phone's passcode, checklist of
  what to back up (photos, videos, documents, music, messages, contacts),
  then automatic wireless backups while charging, incremental, restore by
  date, phone shows in the Files sidebar. Android: full control via our Hub
  app. iPhone: libimobiledevice (trust prompt, backups, photos); music to
  iPhone is locked by Apple.
- **Real AirDrop:** today LocalSend (other side installs the app). Google made
  Quick Share talk to AirDrop on its own (Nov 2025); the open-source OpenDrop
  project speaks AirDrop but needs specific Wi-Fi chips. Test on the prototype,
  lawyer check first.

## Rules that carry forward
- Extreme lightness with a hard budget; ceilings only go down.
- Runs on any computer: no feature needs a graphics card or emulates another platform.
- Features are add-ons from git repos; the base stays minimal.
- Apple's discipline and refinement, not Apple's look. Study macOS/Windows
  behavior, never their code.
- No cloud, no accounts, no keychain. Copy ideas, never code, from GPL/closed projects.
- Signing (cosign) paused until a public release.
- Commit only to `screenshots`; ask before main. Ask before building when T is
  just brainstorming.
