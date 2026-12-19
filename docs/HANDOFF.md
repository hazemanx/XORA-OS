# XORA OS: where we left off

> Read this first in a new session, together with the full plan (Tech Wave
> project doc `claude/xora-os-plan.md`). Last updated: 2026-12-19.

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

## State of the last run (run 32, 2026-12-15)
Desktop healthy; Clock and Now Playing cards render and respond to clicks.

| Measure | Result | Ceiling |
|---|---|---|
| Idle memory | 1,243 MB | 1,325 MB |
| Idle CPU | 0.31% | 1% |
| Boot | 15.1 s (both starts ~15 s) | 13 s: **OVER** |
| Services | 22 | 23 |
| Disk | 7.5 GB | 8.5 GB |
| Wake-ups/s (new) | 156 | 200 (tighten after 5 runs) |

**Open issue:** boot is over the 13 s ceiling. Earlier runs swung 11.9 to 16.7 s
on GitHub's machines (device setup alone varies 4-5 s). Look at the slowest
items in metrics.txt before changing anything; don't loosen the ceiling.

## Done recently
- Widget design rules (`docs/design/widgets.md`), shared QML style library
  `org.xora.ui` (Theme, Card, IconButton), Clock card and Now Playing card
  (any player through MPRIS). 12-hour clock fixed, even spacing, stock KDE
  Connect widget removed from the desktop until the XORA Phone card exists.
- Fixed the black login screen: the rounded-corners plugin had been built
  against newer KDE libraries (KF 6.33) than the image ships (6.32), so KWin
  quit. Now the plugin build can't upgrade shipped packages, the final image
  drops any plugin that uses a missing function, and the test fails if
  plasmashell or kwin_wayland isn't running.
- Nothing is upgraded in the final image; it ships the base image's exact versions.
- Speed check: wake-ups per second added; boot judged on the faster of two starts.

## Waiting on T's decision
- **Glass off on battery** (`/etc/xdg/powerdevilrc` + `light-mode ac|battery`)
  is in the branch, but T said Apple wouldn't do this. Offered to remove it; no
  answer yet. Don't build on it.
- Whether to keep the wake-ups check (test-only, invisible) — probably yes.

## Next up (in order)
1. Fix or explain the boot-time overage.
2. Widgets: XORA Phone card, then Today, then Weather. Then music island, dock
   magnification and favorites tray, XORA menu, Control Center, lock-screen widgets.
3. Store / Updates / Restore app (design screens first).
4. Size-cutting pass; real-hardware USB test; PR to main.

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
