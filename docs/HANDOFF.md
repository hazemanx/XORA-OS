# XORA OS: where we left off

> Read this first in a new session, together with the full plan (Tech Wave
> project doc `claude/xora-os-plan.md`). Last updated: 2026-12-28.

## Night of 2026-12-31 to 2027-01-01 (new chat)
- ARM build 42 (4,664 MB) and PC build 106 (1,265 MB, 0.29% CPU, 10.8 s boot) passed with the
  three-minute freeze wait, app store address, taller window and the Get Apps fix.
- Proven on emulated ARM: updates and going back 9 of 9; backups, locking, recovery key and
  Android copies 60 passed, 1 skipped; app store 4 of 4.
- Nearby and Windows apps pass on a real ARM machine (runs 53139183167, 53139185704, 2027-01-01).
  Use `nearby.yml` and `windows-apps.yml` for these, not the emulated `more` part: that computer
  stalled after almost four hours, restarted without a word (fits the three-minute watchdog) and
  sat at the sign-in screen, so everything after it failed.
- Still unproven: sending a Word file as a PDF on ARM (it said the file couldn't be converted).
- **Real fault, fixed:** on ARM, when the system's core process (PID 1) crashed, the chip's timer was
  switched off too and the computer stayed frozen for good. `CrashAction=reboot` in
  50-xora-steady.conf restarts it instead. PC kept its timer, but gets the same setting.
- Freeze protection with the three-minute wait, run 53154323595: ARM passes everything (crash,
  core crash, total freeze, power cut). PC the same; its one "FAIL" was a limit 4 s too strict
  (half the wait can already be gone). Earlier green ARM "hang" results were false. Each real
  computer has its own timer chip, so this has to be proven again on the one we pick.
- ARM build 43: 4,639 MB after the first trim (25 MB smaller).
- Sign-in failures were the test: it restarted only the sign-in screen. It restarts the computer now.
- Before a beta: a real computer, new ISOs, an update channel apart from `:preview` (every passing
  ARM build goes there), signed updates, a way to report problems.
- Next: drive locking with a recovery key (plan shown to T first; he hasn't answered yet).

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

## Added 2026-12-28: Migration, stage 1 (plan: Tech Wave doc xora-bridge-plan)
- `system_files/usr/libexec/xora/migrate`: drives, BitLocker unlock, report,
  `identify FILE`, this computer's parts. Read-only, runs nothing it finds, no
  background part. Page: `build_files/hub/MigrationPage.qml` (also "check" mode
  without the sidebar, used on the USB).
- `system_files/usr/share/xora/old-apps.json`: what XORA says about 187 Windows
  and Mac apps. `tests/migrate/arches.py` refreshes which Flathub apps exist for
  Intel and ARM. "untested" when unsure; "tested" only after a real try.
- USB: "Check This Computer" in the welcome window and the dock
  (`installer/files`), with a polkit rule so it can open the PC's own drive.
- NTFS: the kernel's ntfs3 is asked for first, because Fedora's usual ntfs-3g
  can't read OneDrive files. udisksctl's --key-file doesn't work for BitLocker,
  so the key is typed to it.
- Tests: `tests/migrate/run.sh` (Migration check, 2 machines), `tests/hub.sh`
  (XORA window: pictures in about 4 minutes, ci-logs `hub/`), and the ISO test
  clicks through it beside a pretend old Windows drive and compares the drive's
  fingerprint before and after.
- ARM ISO: `.github/workflows/iso-arm.yml` on branch `iso-arm`, built from
  `xora-os-arm:preview`. No Secure Boot check, emulated and slow.

## Added 2026-12-27: ISO, Windows Apps, Nearby and more
- **ISO** (`docs/ISO.md`): `.github/workflows/iso.yml` builds it, `iso-try.yml`
  uses it like a person (USB start with Secure Boot, install, first start,
  account, sign in, desktop). Only a full pass publishes `xora-os-pc:preview`,
  which installed PCs update from. Branch `iso` runs just this. UEFI PCs only.
- First full pass: ISO run 52102731094 (2026-12-27).
- **First start** (`build_files/41-first-start.sh`): Fedora's Plasma Setup keeps
  its texts and wallpaper path as UTF-16 inside the program and is patched by
  Fedora (Default wallpaper, .jxl), so upstream's source misleads. The script
  prints WARNING if a text isn't found after an update.
- **Windows Apps** (`windows-apps`, tests/windows.sh): add-on, one box per app.
  PC: GE-Proton + umu, Wine 11.23 for FL Studio. ARM: one translator for
  everything (see "One translator on ARM"). Files asks
  "launch this file?" first; that's KDE's safety question. Needs 6 GB free.
- **Nearby** (`nearby`, `xora-quickshare`): LocalSend + Quick Share, one list of
  people. AirDrop not in. Never tried with a real phone.
- **Free up phone space, Get Apps, Notification Center + weather (Open-Meteo,
  free for non-commercial use only), Settings entries, File/Window menus for
  Office and Mail.**
- **ARM** publishes `xora-os-arm:preview` after a passing run, so it has an
  update source.

## Earlier full run (run 64, 2026-12-22): all checks pass
| Measure | Result | Ceiling |
|---|---|---|
| Idle memory | 1,264 MB | 1,325 MB |
| Idle CPU | 0.3% | 1% |
| Boot | 12.1 s (faster of two starts) | 13 s (not lowered yet) |
| Services | 23 | 23 |
| Disk (system, without user apps) | 6.4 GB | 6.6 GB |
| User apps (Office, Mail, Nearby Share + runtimes) | 3.7 GB | reported only |
| Wake-ups/s | 155 | 200 |

## Progress, three separate scores (T's call, 2026-12-21)
Tracked apart so design and testing don't blur the functionality number.
| Score | Now | What it counts |
|---|---|---|
| Functionality | PC ~88%, ARM ~80% (2026-12-27) | What the OS can do, working on the test machine |
| Design | ~10% | XORA's own look (icons, font, water wallpapers, sounds, restyle); only colors/wallpaper/font picked so far |
| Testing | ~35% | Automated test machine every push (strong); real hardware, real phones, battery, sleep, drivers: not started |

Functionality left: Phone Sync finish (iPhone backup, restore by date, free up
space, Settings page) and calls through the computer; XORA Nearby; Handoff;
basic menus for apps that send none (Office, Mail); dock magnification;
Mission Control polish; Store / Updates app; Settings pages; Activity Monitor
energy view; Time Machine-style backups; power the Apple way; Today, Weather,
Notification Center, lock-screen widgets.

## Software Update, Backups, Phone (2026-12-26)
One small Qt program, `build_files/hub` (`/usr/libexec/xora/xora-hub
update|backups|phone`), with helpers in `/usr/libexec/xora` that answer in JSON.
Tests: `tests/care.sh`; report `care.txt`, shots 30-45.
- **Software Update** (`update`, `update-root`, polkit `os.xora.update.*`): the
  base's silent timers are masked (rpm-ostree, Flatpak, bootc). A daily look
  tells the user once per version and installs nothing. Update Now covers the
  system and apps; it works on beside the running system. The automatic
  checkbox is off and needs the password. Go Back needs the password and turns
  automatic off. What's new comes from `whatsnew.txt` (edit before a release).
- **Backups** (`backup`): restic, any USB drive, hourly look, backs up at most
  every 6 hours. Picking a drive asks: Keep It Open or Lock It. Locking shows
  what can be lost, asks for a tick, a password (8+), shows a recovery key once
  and checks the last 8 characters were written down. Three keys open a locked
  backup: password, recovery key, this computer (~/.config/xora/backup.key);
  no other way in. A drive's backups from another computer can be opened with
  either of the first two. Restores go to ~/Restored and never overwrite.
  Kept light (T's rule): about a month of history, no index on the computer,
  small memory target, ceiling 250 MB in the test.
- **Archive** (same helper: biggest, archive, bringback, drop): moves big things
  to the drive. The copy is read back and compared file by file before anything
  here is deleted. Archives and phone copies are never thinned out.
- **Phone copies** go straight to the backup drive, not this computer, unless
  "Keep phone copies on this computer instead" is ticked.
- **iPhone by cable** (`iphone-cable`): photos and videos through
  libimobiledevice and ifuse. Tried only with a pretend phone.
- Known: the top bar's clock (KDE's) shows up to a minute behind the desktop
  clock card on the test machine; cause not found yet. Firmware updates aren't
  in Software Update yet (the App Store shows them).

## Send as / Save As for documents (2026-12-26)
`convert-as` also turns PDF pages into PNG or JPEG pictures (`pdfpng`,
`pdfjpeg`; more than one page goes into a "<name> Pages" folder) and Word,
Excel, PowerPoint, OpenDocument and text files into PDF, using the converter
inside the Office app (`x2t` in the ONLYOFFICE Flatpak) with no window and no
network. No LibreOffice needed. Quick test on Intel and ARM: "Send as check"
workflow, `tests/convert.sh`.

## Terminal + Developer Tools (run 64, verified)
- **Terminal** is a standard app again (Konsole kept from the base, named
  "Terminal", XORA profile: Breeze colours, 12 pt mono, no in-window menu bar
  since the top bar has its menus). In the app grid and search, not the dock,
  no key by default (Settings > Keyboard > Shortcuts). Fedora's Toolbx welcome
  text is switched off (/etc/skel/.config/toolbox/host-welcome-shown).
- **Developer Tools on demand**, like the Mac's Command Line Tools:
  `/usr/bin/xora-devtools install|status|update|remove`; typing gcc, make,
  node, cargo, go, clang… in Terminal offers to install them
  (/etc/profile.d/xora-devtools.sh). They live in a toolbox container
  "developer" (fedora-toolbox:44: gcc, g++, clang, make, cmake, ninja, gdb,
  Node.js + npm, pip, Rust + cargo, Go, autotools) that shares the home folder;
  launchers in ~/.local/bin run them, with a clean PATH inside so a launcher
  can never call itself (run 62 found that loop: it ran the test machine out
  of processes). Install took 51-97 s on the test machine. Verified: C, Node,
  Python, Rust and make all compile/run, in Terminal and over SSH.
- Also: flatpak-system-update.timer waits 1 h after start (it ran during the
  idle-CPU measurement in run 63). Hostname set to "xora" in /etc/hostname, but
  the prompt still says xora@fedora: something sets it at first boot; to fix.
- Open question for T: a new name for Files (Finder's role): he suggested
  "Library" or "Archive".

## Day-in-the-life test (run 61, 2026-12-22; tests/day-in-life.sh)
Real apps used like an office worker, a coder and a creator on the 4 GB test
machine. Shots: ci-logs screenshots/tour/d*.png; report day-in-life.txt.
- Worked: Browser (Firefox) on the web, Super+Z side by side with Files;
  Text Edit; VS Code installed from the store in 46 s and opened; Office
  writing a document; Mail; Kdenlive + GIMP installed in 55 s and opened an
  image; Music; Show All Windows with 11 windows open.
- Memory: 2.2 GB with browser + Files, 2.6 GB with 11 windows open, of 3.9 GB.
  Nothing froze or crashed.
- Problems found: (1) no Terminal for coders (removed on purpose), and no
  compilers on the system (gcc, make, node; toolbox and distrobox are there):
  idea, a Developer add-on (Terminal + toolbox) in the store, hidden for
  everyone else. (2) Most third-party apps keep menus in their own windows
  (VS Code, Office, Kdenlive, GIMP, Browser): the biggest Mac-feel gap.
  (3) Window buttons differ per app (VS Code and Office draw their own).
  (4) VS Code and Office push sign-ins and AI on first start.
  (5) Test-script bugs (typing across lines, closing apps between scenes)
  fixed after the run; to be confirmed next run.

## Done most recently
- **Top bar like the Mac** (run 59, verified): `org.xora.menubar` shows the
  app in front in bold ("Files"), then that app's menus (KDE's app-menu
  widget). With no app in front (desktop) it shows its own desktop menus,
  titled "Files" like Finder: File (New Files Window, New Folder on Desktop,
  Find, Recent Files), Edit (Clipboard History, Emoji), View (Show All
  Windows, Show Desktop, Wallpaper), Go (Home, Desktop, Documents, Downloads,
  Pictures, Music, Applications, Phone Backup, Network, Trash), Window, Help
  (Keyboard Shortcuts, About This Computer). **Tuck arrow** `org.xora.tuck`
  left of the status icons: points right = click to hide Phone, Capture and
  the status icons; points left = click to bring them back; Control Center and
  clock stay; remembered. Works by setting the neighbours' status to hidden
  (the top bar already hides those), so nothing extra runs.
  **Known gap:** Office (ONLYOFFICE) and Mail (Thunderbird) don't send menus to
  the top bar (seen in run 58 shots); idea: a basic File/Window menu for such
  apps. Desktop menu titles sit a little tighter than app menus (design phase).
- **Phone Link** (runs 53-58, verified run 58 on the test machine): pair a phone once over Bluetooth, like a car.
  Phone icon in the top bar (`org.xora.phone`, left of Capture), helper
  `/usr/libexec/xora/phone` (status JSON, pair, mirror-iphone,
  mirror-android, messages, send). Build: `build_files/57-phone-link.sh`
  (report in /usr/share/xora/phone-link.txt).
  - iPhone texts and contacts: **imsg** v0.5.0 (MIT, gnufood/imsg; Bluetooth
    MAP/PBAP, what cars use), pinned release binary + SHA-256, in
    /usr/lib/xora/bin. The menu shows recent texts and has a To / Message /
    Send row.
  - iPhone notifications: **ancs-client** 1.1.4 (MIT, codeberg chf/ancs-client;
    Apple's notification service for watches/cars). No Fedora 44 Copr build,
    so built from source in the plugin stage (git tag, cargo, dbus-devel). User service only enabled once an
    iPhone is paired (Apple vendor id 004C + phone icon in bluetoothctl).
  - iPhone mirroring: **UxPlay** 1.73.7 (GPL-3.0, Fedora package, unchanged;
    AirPlay, view-only). Runs only while on (max 2 h); network discovery (avahi,
    otherwise off) is started with it and stopped after, allowed by
    /usr/share/polkit-1/rules.d/50-xora-mirror.rules; firewall service
    `xora-mirror` opens the AirPlay ports.
  - Android mirroring with mouse and keyboard: **scrcpy** v5.1 (Apache-2.0)
    official static build with its own adb, /usr/lib/xora/scrcpy, SHA-256
    pinned. USB the first time (USB debugging), then the menu's Mirror Screen.
  - Android backup/texts/notifications stay with Phone Sync + KDE Connect;
    the menu shows battery, last backup, Back Up Now, Open Phone Backup.
  - Not testable on the test machine (no Bluetooth, no phone): actual pairing,
    texts, notifications, mirroring a real phone. Verified: everything
    installs, the menu, every button's no-phone message, the AirPlay receiver
    starting and announcing itself as "XORA" on the network (AirPlay record
    seen), network discovery starting with it and stopping after, the window
    named "iPhone Screen" in the dock. Next: test with T's real phones.
- **Phone Sync v1 + Night Light tile** (run 47, verified). `phone-sync` backs up
  a nearby paired Android phone (paired through Phone / KDE Connect) into
  ~/Phone Backup/<phone>/: Photos & Videos (DCIM, Pictures, Movies) and
  Documents (Documents, Download) on by default, Music off. Copies only new or
  changed files, never touches the phone, skips thumbnails and hidden files.
  A 15-minute user timer backs up a nearby phone that is charging, at most
  once an hour; nothing runs if Phone isn't running. Control Center gains
  "Back Up Phone" and "Night Light" (on until turned off; schedule stays in
  Settings). Test: a fake phone folder, 3 files first time, 0 the second.
  iPhone support, the Settings checklist page, restore by date and "free up
  space" are the next steps.
- **Quick Look** (runs 48-49, verified): select a file in Files and press
  Space; Space or Esc closes, Left/Right walks through the folder (or the
  selected files), Enter or the Open button opens it. Photos, PDFs (first 30
  pages via pdftoppm, cached), text, video and music (Qt Multimedia; falls back
  to the icon if missing), anything else shows its icon, type, size and date.
  Our own small Qt program (build_files/quicklook, MIT-style own code), built
  in the plugin stage against the image's exact Qt; installs to
  /usr/libexec/xora/xora-quicklook and quits when closed. Space works because
  Dolphin 26.04+ lets service-menu actions have keys: /etc/skel ships
  ~/.local/share/kxmlgui5/dolphin/dolphinui.rc (version 1, ActionProperties
  only; Dolphin merges it) giving "Quick Look" Space and taking Space off
  Selection Mode (still on the toolbar). Also in the right-click menu.
  The patched-Dolphin add-on (dolphin-quicklook) was ruled out: it replaces
  the whole Files app.
- **Super+Z snap picker + Snap Assist** (runs 50-51, verified): our own KWin script
  `xora-snap` (system_files/usr/share/kwin/scripts/xora-snap). Super+Z shows
  four layouts at the top of the screen; click a zone and the window you were
  using fills it (8 px gaps). Snap Assist then offers the other open windows
  (thumbnail, icon, title) in each empty zone; click one to fill it, Esc or
  15 s to dismiss. Enabled in /etc/xdg/kwinrc. Verified in run 51: Super+Z put
  Files in the left half, Snap Assist offered the second Files window, one
  click filled the right half. Quick Look fix verified in run 52: flipping from a photo
  to a text file showed an empty page (the view was picked before the new file
  reached it); now picked after.
- **Standard shortcuts** (run 46, all verified): Super is Command / the Windows
  key. Super+Q close/quit, Super+M or Super+H minimize, Super+Ctrl+F full screen,
  Super+L or Super+Ctrl+Q lock, Super+Shift+3 / Super+Shift+4 / Super+Shift+S
  screenshots, Super+I Settings, Super+. emoji, Ctrl+Shift+Esc Activity Monitor
  (System Monitor renamed). Full table: docs/shortcuts.md. Defaults in
  /etc/xdg/kglobalshortcutsrc and, because the window manager, desktop and lock
  only read the user's own file, copied to /etc/skel for new accounts
  (build_files/52-shortcuts.sh). **Create shortcuts:** Control Center > Shortcuts
  opens Settings > Keyboard > Shortcuts; Add New assigns any key combination to
  an app, command or script. Capture and Control Center are listed there too.
- **Navigation and control phase** (see next-phase plan), all verified in run 44:
  Snap Layouts (KZones; drag a window to the top, six layouts), Clipboard
  History (Super+V), Control Center (`org.xora.controlcenter`, Super+A: Wi-Fi,
  Bluetooth, Nearby Share, Do Not Disturb, Capture, display, sound), Capture by
  Super+Shift+5. Keys live in NoDisplay shortcut entries
  (/usr/share/applications/xora-*.desktop) that call
  `/usr/libexec/xora/open-widget`; Plasma's own per-widget shortcuts didn't
  respond to key presses, so the widgets carry unlikely ones
  (Super+Ctrl+Alt+Shift+F11/F12) only so their activate action exists.
- **Capture menu** (top bar, right side; `org.xora.capture` plasmoid,
  `/usr/libexec/xora/clip`): Screenshot (Selected Area, Window, Whole Screen),
  Record Screen (same three), Clip (keep last 30 s / Save Clip) shown only with
  a real graphics chip and the Clip add-on (GPU Screen Recorder Flatpak).
  Spectacle captures. Verified by pointer in the test drive. **Open issue:** the
  Super+Shift+5 shortcut set in the layout didn't register (nothing in
  kglobalshortcutsrc); fix next.
- **Office essentials:** first boot installs Office (ONLYOFFICE) and Mail
  (Thunderbird ESR); Microsoft-size fonts; VPN (OpenConnect, OpenVPN); network
  scanners + Scanner app; printing starts on demand (only cups.socket: disabling
  cups.service had turned printing off, and cups.path started it at every boot).
  Work bundle (Teams, Zoom, Slack) listed in features/catalog.json for the store.
  **Note:** ONLYOFFICE shows AI Chat, AI Tools and Clouds in its sidebar; hide
  them (T keeps AI and cloud out).
- Test machine no longer auto-locks during the test; speed check waits for
  first-boot apps; disk counts the system without user apps; top wake-up
  sources logged (wakeups.txt).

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

## Everything built so far (in the image on `screenshots`)
| Area | What's in |
|---|---|
| Base | Fedora Atomic Kinoite 44 + KDE Plasma 6.8 as a bootc image (Universal Blue template); PC build; ships the base's exact package versions |
| Name and look | XORA OS name, XORA wallpaper (also sign-in and lock screen), black-and-purple colors, Manrope font, XORA squircle icon set, dark theme, KDE welcome app removed |
| Top bar | XORA menu (launcher), bold app name + app menus at the top like the Mac, desktop menus when no app is in front, tuck arrow, Phone, Capture, status icons, Control Center, clock "Sat Dec 19 1:10 PM" |
| Dock | Floating dock, always visible: Messages, Browser, Files, Apps grid |
| Mac feel | Window buttons on the left, Super+Tab shows one big icon per app, Super+Space search mid-screen, genie minimize, notifications top right, shorter animations, wobbly windows off, no on-screen keyboard |
| Window effects | Glass, fully rounded corners, smooth resize (built against the exact KWin, dropped automatically if they don't fit); all turn off by themselves on computers with no graphics chip |
| Plain words | Apps renamed (Files, Browser, Messages, Phone, App Store, Settings, Music, Photos, Preview, Text Edit); crash reporter, admin mode, disk-usage and find-files tools removed; Files right-click menu trimmed |
| Widgets | Design rules, shared style library `org.xora.ui`, Clock card, Now Playing card (any music app) |
| Save As | Right-click in Files: Save As and Send to Phone As (JPEG, PNG, PDF, One PDF, smaller MP4, MP3, FLAC, plain text; Word/PDF from documents with the Office add-on) |
| Sharing | LocalSend as "Nearby Share" (installs two minutes after first boot), KDE Connect for the phone |
| Power | power-profiles-daemon instead of tuned; lid closes to sleep, stays awake when docked; background services trimmed to 22 |
| Speed | Boot chores moved to build time; app-store refresh off the start-up path |
| Features catalog | `features/catalog.json`: add-ons from git repos, what's not being done and why |
| Testing | Every push: build the image, boot it, sign in, screenshots, a pointer test drive, Save As checks, health check, and the hard budget (memory, CPU, boot, services, disk, wake-ups) |

## Full to-do for the OS
**Next phase (in order):**
0. Navigation and control phase: done except Mission Control polish.
1. ~~Screenshot menu~~ done (fix the Super+Shift+5 shortcut; Mac-style corner
   preview with Markup, Copy Text, Share still to come).
2. ~~Office essentials~~ done (hide ONLYOFFICE's AI and cloud entries).
3. Device sync (v1 Android backup over Wi-Fi done; Phone Link pairing,
   texts, notifications and mirroring done, see above): plug in or pair, trust with phone passcode, choose what to back
   up, automatic Wi-Fi backups, restore by date, free up phone space; then the
   personal server as a destination.
4. XORA Nearby (AirDrop-style, LocalSend protocol, scan-a-code fallback).
5. Handoff (links, documents, music between devices).
6. Dock magnification (setting, off by default) and favorites tray.

**Widgets and system pieces:** XORA Phone card (replaces the stock KDE Connect
widget), Today, Weather, music island (top center), XORA menu (Apple-style
menu, not a launcher), Control Center, lock-screen widgets, Notification Center.

**XORA Music for the desktop (later; T said not yet):** port T's music player
`hazemanx/XORA-MP-RORK-2026` (built in Rork) to XORA OS for computers, keeping
its functions and design (Cover Flow front/back art, metadata lookup, import
check, FLAC tags; local-first, no streaming, no accounts). Not started.

**XORA apps:** Store / Updates / Restore app (design screens first); Settings
pages for glass levels and font-per-part; Activity Monitor with an energy view;
Time Machine-style backups; Migration Assistant.

**Power, the Apple way (invisible):** App Nap, batched wake-ups, chores only
when plugged in and idle, services started on demand, hardware video decoding
in the browser, lower refresh rate when the screen is still.

**Design phase:** XORA's own icons, typeface, water wallpapers (day/night),
sounds; restyle every piece above; trim KDE leftovers in menus (Activities,
Assign Tags, Compress); rename window titles ("Home — Dolphin").

**Shipping:** size-cutting pass toward 4 GB; installer ISO; real-hardware USB
test; pull request to main; Intel Mac build after the PC build is solid;
hardware prototype (AMD/Intel mini PC from a Chinese ODM) with per-machine
driver and power tuning; image signing before the first public release;
real AirDrop study (OpenDrop) with a lawyer's check.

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
- No cloud, no accounts. Copy ideas, never code, from GPL/closed projects.
- Signing moves up: before anyone else tests (T, January 2). Was paused until the public release.
- Commit only to `screenshots`; ask before main. Ask before building when T is
  just brainstorming.

## Build reports and must-have apps (2026-12-28)
- `tests/report/`: every full PC test, ARM build and passed ISO compares itself
  with the last one that passed and names the parts that grew. Reports are on the
  `ci-logs` branch under `builds/` (`pc.md`, `arm.md`, `pc-iso.md`, `arm-iso.md`)
  and on the run's own page. It never fails a build; `budget.json` does that.
- Migration's report starts with one plain line ("You're ready to move", "Don't
  switch yet"). Only the apps someone taps as must-haves decide it.

## Speed Test (2026-12-28)
- `build_files/speed/speed.c` is the engine: the same C, `clang -O2`, on every
  machine. Built in the `nearby` stage, installed as `/usr/lib/xora/speed`.
  `/usr/libexec/xora/speed` runs it and measures start-up, app opening, memory,
  battery, sleep and an FL Studio export. Nothing runs unless someone asks.
- 1,000 = one M1 core at 3.2 GHz (`speed-machines.json`). GitHub's rented M1s run
  slower (2.4 to 2.9 GHz), so the bar is worked out per GHz by `speed-m1.yml`.
  It's an estimate: replace it once a real MacBook has run `speed.c`.
- FL Studio export on the rented PC: 429 s and 422 s for the same song.
- Not tried yet: a real battery, real sleep, real heat, any real computer.

## Steady: freezes, bad updates, a kept version (2026-12-31)
Code: `/usr/libexec/xora/steady` (its header explains it), `steady-notice`,
`update-root keep|let-go|use-kept`. Test: `tests/steady/break.sh` ("Steady
check"), which breaks a throwaway computer; `chips` and `only` pick what runs.
- **Freeze:** kernel lockups count as a crash after 40 s and restart after 10 s;
  the chip's watchdog restarts a system that can't answer for 60 s. A frozen
  screen with a working system underneath isn't covered yet.
- **Updates get three tries.** Installing one arms a counter the start-up menu
  itself counts down (`/boot/grub2/custom.cfg` + `xora.env`, needs /boot on ext4,
  as the installer makes it). Accepted once the screen has been up 40 s. Otherwise
  the version before starts, stays, turns automatic updates off, tells the user,
  and that version isn't offered again (`/var/lib/xora/steady/skip.json`).
- Only one side may switch back: menu and system both doing it lands on the bad
  version again (found by the test).
- **Keep This Version:** one pinned version that updates don't push out.
- PC: all checks pass (run 52993845698): crash back in 32 s, hang in 83 s.
- Protection starts with the first update installed FROM a version that has this.
- PC run 103 tested the day before's system: GHCR handed out the old image right
  after the push. The PC test now waits for the new one and checks what's running.
- Not tried: Secure Boot with the counter, a real computer, sleep and the watchdog.

## One translator on ARM (2026-12-30)
- T's call: the translator FL Studio was proven on (Hangover 12.0-rc3) runs every
  Windows app on ARM. A finished blank box is copied for each new app.
- Against the old one (GE-Proton + umu), two runs each: both 12 of 12 reliable;
  Notepad++ opens in 1.8 s (was 2.2 to 3.2), 231 MB of memory (was 316). First
  install 10 s (17 before the blank box). Download 375 MB, 2.4 GB on disk.
- Hangover ships without .NET: wine-mono is added (x86 and arm64), or .NET apps
  don't open. Web views (Gecko, 208 MB) didn't work in a short try, left out.
- Passes: Notepad++, 7-Zip, a 32-bit portable app, .NET 32 and 64, FL Studio.
- A trimmed engine (1.0 GB) passed the small apps, not tried with FL Studio.
- **Ableton Live 12 on ARM: opens, not usable yet.** Not in the recipes.
  - A song that uses Max devices freezes at "Starting Max": the main thread polls
    every 100 ms for something that never comes. Same on one core and with every
    FEX setting tried (multiblock, maxinst, TSO, no AVX, x87, SMC checks), so not
    timing. With `Resources/Max` moved away the song opens. PC with the same Wine
    opens everything. Next: what thread 0224 of `waits.txt` does after its last wake.
  - Attaching winedbg kills a thread by itself: don't trust what follows it.
  - Drawn wrong (black strip) on plain Wine, PC too: `WINE_D3D_CONFIG=renderer=vulkan`.
  - "Serious program error" is Wine's msvcp140 lacking a function: remove Wine's C++
    DLLs, run vc_redist x86 and x64 with /repair (not /install), override native.
    With that and Vulkan, plain Wine on PC opens and plays the Suite demo song.
- **Saved translation (ARM, T 2026-12-30):** `FEX_DISKCACHE=1`, set by
  `windows-apps`, 512 MB at most per app, in the app's own box (AppData/Local/
  fex-emu), gone with the app, marked CACHEDIR.TAG so backups skip it.
  - FEX compares the app's code (128-bit) and keeps chips and settings apart, but
    never checks the saved file itself (`crc = 0, // todo`): damaged, FL Studio
    didn't open at all. So XORA seals it (`saved-work.json`: size + SHA-256) when
    the app is closed, checks before opening, and throws it away if the seal is
    missing (crash, power cut), wrong, or from another translator. 375 MB takes
    about 0.25 s. `FEX_DISKCACHEVALIDATION` is a debug mode, not a safety switch.
  - FL Studio: window 13.6 s fresh, 10.7 s saved; processor time in the first
    half minute 43 s, now 28 to 32 s. Long export unchanged. 308 MB for FL.
    Tests: `tests/recipes/fl-safe.sh`, `fl-cache.sh`, one line in windows.sh.
  - Later: storage. Ideas: a total limit, oldest first, compress when idle.
- **Where Ableton splits (2026-12-30 evening).** PC and ARM recordings of the same
  song (`ableton-why.sh`, plain Wine both) match up to Max's `Lato-Bold.ttf`. PC
  then measures text and opens arial.ttf. ARM finishes a font lookup ("Bitstream
  Vera Sans", not found) and the main thread goes into a 100 ms timed wait on a
  condition variable that nobody signals. Taking out v8, maxclang, jsrepl, sqlite,
  maxurl, cefaudio, live.guilib, gl2/sketch, max~, patcherdriver one at a time, or
  adding Arial and friends, changes nothing. Next: which thread signals that
  address on PC, and what it does on ARM (0x1FF08408 in the ARM run).
- ARM build 52828911983 (saved translation) failed only on size: 4,711 MB against
  4,700; no part grew by 1 MB, so look at what the running system wrote.
- Ableton's Max freeze isn't the missing WebView2 either (installed on ARM with
  its own setup, still freezes).
- ARM build 52764089351 and the PC test 52772380013 passed with this.

## FL Studio on ARM (2026-12-30)
- Recipe engine for aarch64: Hangover 12.0-rc3 (Wine 12, FEX), unpacked from its
  Debian packages. `HODLL=libwow64fex.dll`: the default 32-bit mode hangs on the
  Visual C++ installer. `FEX_X87REDUCEDPRECISION=1`: about nine times faster on
  FL's demo song. FEX_TSOENABLED=0 stops FL from exporting at all; the other
  settings made no difference (`tests/recipes/arm-speed.sh`).
- Sound: FL's demo song is random. Twelve exports each on PC and ARM: a handful
  of versions of the bass, three of them seen on both, equal to 0.01 dB; one
  export in 14 on ARM was a version not seen in 16 on PC.
- Rented 4-core ARM: load 28 to 31 (PC 21 to 27), export 667 s (PC 384 to 453).

## Drive locking (branch `drive-lock`, January 1, evening)
On for everyone, new installs only. T decided this, and the Dell Latitude 7455 as the beta computer.
- Passed on a pretend PC (run 53210453520): first start opens by itself, the welcome screens' password becomes the drive's, the one-time key goes, a wrong password is refused, a change in Settings is caught at the next sign-in, a change in Terminal at once, the recovery key opens it.
- How: `xorapass` stands in for chpasswd in the welcome screens; PAM lines in `plasmalogin`, `login` and `passwd` (NOT in `postlogin`: authselect writes that again on the computer); `build_files/parts/xora-drive.cil` lets only this helper near the keys; `cryptsetup-pre.target` is never reached unless asked for, so the first-start step hangs on `sysinit.target`; bootc leaves the disk read-only after installing.
- Not done: ARM run; a real install from a USB stick (`installer/lock-drive.py` and the %post in `installer/xora.ks` are written, never run); update and go back on a locked computer; the prompt's words, logo and keyboard layout; the recovery key page's second and third steps haven't been looked at.
- After a change in Settings, the old password still opens the drive until the next sign-in, and unlocking the screen doesn't count as one.
- Never push this to `arm`, `screenshots` or `main` until all of that passes.
- `iso-lock.yml` builds the USB stick from `drive-lock` and installs it locked. `iso-try.yml` ignores its `promote` input and always publishes `:preview` when it passes, so never call it from a test branch.
- Recovery key page: every step looked at, January 1. The start-up prompt's words and logo need our own start-up screen theme, which waits for T's go on the Fedora logo.
- FOUND January 1: every USB install so far, PC included, ended with "The installer will now terminate" after XORA was copied. Fedora's default layout adds /home and /var, which a bootc install never mounts, and the folder name was missing. Fixed on `drive-lock` (installer/files profile `default_partitioning`, `--stateroot=default`); must also reach `screenshots` and `arm`. The test now fails on any installer error.
- The locked USB install worked on a pretend PC (run 53234580602): the welcome screens' password opened the drive after a restart.
- T's idea, NOT to be built yet: a XORA server (Xserve-like, bring your own drives, slot-loading CD/DVD), perhaps with Nextcloud inside.
- Locked USB install, January 1, 11 pm (run 53243053048, fresh ISO): installer finishes without an error, drive locked, welcome password becomes the drive's, wrong password refused, right one opens it. Two FAIL lines in that run are the test's own timing; the sign-in check was added after.
- Black screen on ARM, found January 2: ARM boards name a serial port as their console, so the start-up password prompt went there and the display stayed off. `kargs.d/30-xora-screen.toml` sends it to the display (ARM only). The start test now reads the prompt off the screen. The 7455 needs its own check: `msm` is left out of the ARM start-up files.
- January 2, 2 am: ARM passes the whole lock start test, prompt visible on the display (run 53252098556). PC passes it too with everything below (run 53261183296), updates and going back included. Saved passwords (KWallet) open with the automatic sign-in too (run 53265427040).
- Saved passwords follow a changed password (`wallet` in drive-lock): the key KWallet derives from the sign-in password is kept in `/var/lib/xora/drive/wallet-UID`, root only, and the file is re-encrypted at the next sign-in. Not when another person manages the computer too, since they could reset your password and read them.
- ARM, January 2 (run 53261183296): everything passes, updates and going back included, except that the slow pretend ARM computer met the sign-in screen after the update. The password had probably left memory by then; `xora-sign-in.service` now runs as soon as the drive is open and gives it five more minutes.
- T's answer, January 2: "do what you think is right and do it the way Apple would do it". So: our own start-up screen (plymouth theme `xora`, pictures drawn by `build_files/start-screen/draw.py`, the repo's XORA mark as a stand-in until T has his own), and one password. `xora-sign-in.service` runs `drive-lock opened-by` before the sign-in screen: if the password typed at start-up is one person's current sign-in password, they're signed in. The recovery key or an old password still meets the sign-in screen. Signing out does too.
- `kargs.d/30-xora-lock.toml`: wrong passwords ask again forever instead of restarting after three. Updates and going back work on a locked PC.
- Dell Latitude 7455: `build_files/parts/arm-laptops.sh` puts Stubble (Fedora's package, LGPL) in front of the system, so the laptop's model is recognised and its description handed over. Adds 0.36 MB. `msm` is back in the ARM start-up files (2.7 MB). Secure Boot must be off until we sign. Still to come: an ARM USB installer, and copying Dell's chip files from the laptop's own Windows BEFORE it is erased (sound, battery, full graphics need them; never in the public repo). Known from an owner's report: brightness has no working control, the touchscreen address in the kernel's file is wrong on some units.
- T said yes on January 2 to a guest user, after the lock is finished: off at first, a switch in Settings; no password; a clean desktop; no access to people's files, computer-wide settings or installing for everyone; wiped at sign-out. The owner has to open the drive first. Also to test before the beta: changing your picture, and a second person's password opening the drive.
- ARM USB stick with the lock: `.github/workflows/iso-lock-arm.yml` (branch `drive-lock`; builds the system from the branch, publishes nothing). The older, unlocked one is `iso-arm.yml` on branch `iso-arm`.
- A laptop's own chip files: `installer/files/usr/libexec/xora/laptop-files` runs when the ARM stick starts, reads from the device tree which files the laptop wants, copies them from its Windows (read-only; BitLocker only when Windows left the key in the clear), and the installer puts them in `/etc/firmware` (`firmware_class.path` in kargs.d). "Install XORA" warns first if any are missing. `qcom_q6v5_pas` stays out of the start-up files so it loads once /etc is there. BitLocker can't be tested without a real laptop.
- KWallet's checksum isn't standard SHA-1 (it reads words in the computer's own byte order). `kwallet_sum` was checked against KDE's own code.
- The welcome screens have a "What should this device be called?" step now; the USB test walks through it.

## Security plan (T said yes to all of it, January 2, 5:49 am: "make it as secure as possible")
In this order, on branch `secure` (made from `drive-lock`), merged only after the lock and after asking T:
1. Finish the drive lock.
2. Signed updates. `build_files/parts/signing.sh` makes XORA refuse anything from ghcr.io/hazemanx not signed by one of two keys (a working one and an offline spare). `.github/scripts/publish-signed.sh` signs before the tag moves, in `arm.yml` and `iso-try.yml`. Off until `build_files/keys/xora.pub` and `xora-spare.pub` exist. T has to keep the private keys: never in the repo, never in chat.
3. One password for big changes. Done in `05-xora-password.rules`: adding software to the system, where apps come from, firewall, Thunderbolt, and installing an update yourself. Fedora let any program of the signed-in person do the first without asking. Still to do: installing apps for everyone (Discover, and `get-apps`, which installs quietly and would fail without a way to ask), new users.
   Also in `86-safe.sh`: a XORA firewall zone (Fedora leaves ports 1025 to 65535 open), programs can't look inside each other, ten wrong passwords means a two-minute wait.
4. XORA's own keychain, replacing the old "no keychain" rule: no account or cloud, stronger encryption than KWallet's Blowfish, each app only its own passwords.
5. App permissions: files, camera, microphone.
6. An outside security check before anything is sold.
The kernel stays Linux. From XNU we take the idea only: risky parts walled off from each other.
