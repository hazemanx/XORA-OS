# XORA OS: next phase plan — Dock, Send & Handoff, AirDrop-style sharing

> Planned 2026-12-19. Functionality first; XORA's own look (icons, fonts,
> wallpapers, apps) comes after, in the design phase at the end.
> Works with `claude/xora-os-plan.md` (master plan) and
> `claude/xora-os-handoff.md` (where we left off).

## Priority (updated 2026-12-19, T's call)
Work-first order. Device sync moves up; Handoff and dock magnification move down.
1. Clean-up (step 0)
2. Send menu with Save as (step 2)
2b. Screenshot menu in the top bar, right side (added 2026-12-19): Screenshot,
   Record Screen, Clip (last 30 s on computers with a real graphics chip).
   Spectacle underneath, our own icon and dropdown. Steps 1 and 2 are done.
3. Office essentials (open source first; decided 2026-12-19):
   - Pre-installed: ONLYOFFICE (Word/Excel/PowerPoint files; also lights up
     Save As > Word and PDF for documents), Thunderbird (Exchange mail; watch
     Microsoft's EWS shutdown and Thunderbird's Microsoft Graph support),
     Microsoft-metric fonts (Carlito, Caladea, Liberation), VPN plug-ins
     (OpenConnect for Cisco/GlobalProtect/Fortinet/Pulse, OpenVPN, WireGuard),
     scanner support (sane-airscan + Skanpage).
   - "Work" bundle in the store: teams-for-linux, Zoom, Slack (Flatpaks).
   - Fix printing: cups.service was turned off to save resources; switch it to
     start on demand (cups.socket) so printers work without a running service.
   - Test each on the test machine: Office files open and save, screen sharing,
     a print job to a test printer, VPN set-up screen, enterprise Wi-Fi screen.
4. Device sync (step 5), including freeing up phone storage, then the
   personal server as a sync destination
5. XORA Nearby (step 3), with a scan-a-code fallback for office networks that
   block devices from finding each other
6. Handoff (step 4)
7. Dock magnification (step 1), as a setting, off by default (Apple ships it off too)
8. Design phase (step 6)

## Navigation and control phase (decided 2026-12-20)
Researched what Mac and Windows users reach for in the first five minutes.
Windows' productivity "king" features: Snap Layouts (hover maximize / drag to
top / Win+Z), Clipboard History (Win+V), Quick Settings (Win+A), Snipping
(Win+Shift+S), virtual desktops. Mac's: Spotlight, Control Center, Mission
Control, Quick Look, Cmd+Shift+5. XORA already had search, Overview, app
switching and Capture; this phase fills the rest, before device sync:
1. Snap Layouts: drag a window to the top for a layout picker (KZones,
   GPL-3.0, pinned, XORA shortcut changes). Done in image; test drive
   verifying the picker.
2. Clipboard History: Super+V (KDE's clipboard, verified in the test drive).
3. Control Center: Super+A; Wi-Fi, Bluetooth, Nearby Share, Do Not Disturb,
   Capture, display brightness, sound. Built (org.xora.controlcenter).
4. Capture shortcut Super+Shift+5 (stored as Super+%, how Wayland reports it).
5. Night Light tile in Control Center: built.
6. Quick Look: Space in Files (own small viewer). Built and verified.
7. Super+Z layout picker (own KWin script). Built and verified.
8. Snap Assist after Super+Z (other windows offered in the empty zones). Built and verified.
9. Still to do: Mission Control polish.

## Rules for this phase
- Light first: every piece states its idle memory and must pass the speed check.
  Nothing new runs all the time. Things start when needed and quit when done.
- Reuse what's already in the system before adding anything (KDE's share
  framework, the LocalSend protocol, KDE Connect, converters already installed).
- Works on any computer, no graphics card needed.
- Behavior like the Mac, look stays plain for now. The design phase restyles it later.
- Each step ends with a test-drive check in `tests/tour.txt` and screenshots.

## Step 0 — Clean up before starting
- Fix or explain the boot time going over 13 s (last run: 15 s on both starts).
- T decides on "glass off on battery" (currently in the branch; T said Apple
  wouldn't do it). Remove it if he says so.

## Step 1 — Dock magnification
**What it does:** icons grow smoothly as the pointer moves along the dock,
neighbors grow a little, and everything settles back when the pointer leaves.
On by default, with a size slider and an off switch in Settings. A dot under
running apps; bounce when an app opens.

**How (decide with a short test first):**
- Route A: a XORA dock widget running inside the desktop process that's
  already there (no new program). The question is whether the icons can grow
  above the dock without the dock's empty space blocking clicks on windows
  behind it.
- Route B: a small separate XORA Dock program (Qt/QML) that tells the system
  only the icons are clickable. Costs its own memory (target under 30 MB).
- Pick A if it can grow icons without blocking clicks; otherwise B. Muelle is
  an idea source only.

**Done when:** magnification follows the pointer smoothly, nothing behind the
dock is blocked, idle memory goes up by no more than 15 MB (A) or 30 MB (B),
and the processor rests at 0% when the pointer isn't on the dock.

## Step 2 — Send menu with "Save as" (one share sheet everywhere)
**What it does:** right-click a file, or press Share in any app, and choose
"Send to…": nearby devices first, then save or export options. Before
sending, pick the format. Only formats that make sense for that file, and that
the computer can actually make, are shown.

| File | Format choices |
|---|---|
| Document | Original, PDF, Word (.docx), plain text |
| Image | Original, JPEG, PNG, PDF |
| Several images | Separate files, or one PDF |
| Video | Original, smaller MP4 (for phones and messages) |
| Audio | Original, MP3, FLAC |
| Web page | Link, or PDF of the page |

**How:**
- Build it as a plug-in to KDE's existing share system, so it shows up in
  Files and every KDE app with nothing running in the background.
- Conversions use tools already on the system where possible (image and PDF
  tools, ffmpeg for video). Office formats need LibreOffice, which is big, so
  that's an add-on: the Word and PDF choices for documents appear once it's
  installed.
- Converting happens only after you hit Send, into a temporary copy. The
  original file is never touched.

**Done when:** a document, a photo and a video each show the right choices,
conversions match the format picked, and nothing stays running afterward.

## Step 3 — AirDrop-style sharing (XORA Nearby)
**What it does:** nearby devices show up as round pictures with names in the
Send menu. Tap one and it sends. The other side gets "Accept / Decline" with
a preview, and accepted files land in Downloads. Visibility like the Mac:
Off, Contacts only (paired devices), or Everyone for 10 minutes.

**How:**
- Speak the open LocalSend protocol, so iPhones, Androids, Macs and Windows PCs
  running the free LocalSend app can send and receive. LocalSend's own app can
  then come out of the base, which saves memory.
- Receiving starts on demand: the system listens for connections and starts
  XORA Nearby only when someone actually sends, then it quits (the same way
  launchd works on the Mac). Nothing stays running.
- Paired phones (KDE Connect) appear first, with their own picture.
- Later, a separate study: talking to real AirDrop directly (OpenDrop; needs
  certain Wi-Fi chips), tested on the hardware prototype after a lawyer's check.

**Done when:** two XORA test machines can find each other and send a file,
Decline really declines, "Everyone" turns itself off after 10 minutes, and
idle memory doesn't change when nobody is sending.

## Step 4 — Handoff (continue on the other device)
**What it does:** whatever you're doing on one device shows up on the other,
ready to continue: a web page, a document at the page you're on, a song at
the same second. On the computer it's a small icon at the end of the dock;
on the phone it's a notification.

**How:**
- Start with what already travels over the phone link: web links and files
  (KDE Connect). Add "now playing" handoff using the same media information
  the Now Playing card already reads.
- Two XORA computers: through XORA Nearby (step 3).
- Full Handoff (any app, exact place) needs XORA's own apps and phone OS. It
  grows as those apps get built.

**Done when:** a web page and a song move from computer to phone and back
in one click.

## Step 5 — Device sync (the core of XORA Hub) — moved up to priority 4
**Built so far (v1, 2026-12-20):** `/usr/libexec/xora/phone-sync` plus the
`xora-phone-sync.timer` user timer and a "Back Up Phone" tile. Android over
Wi-Fi through Phone (KDE Connect); photos and documents by default, music
optional (`phone-sync toggle photos|documents|music|charging`); backs up while
charging, at most hourly; new and changed files only. Next: a Settings page
with the checklist and last-backup time, iPhone over USB (libimobiledevice),
restore by date, free up space, then the personal server as a destination.

**Phone Link (2026-12-21, T's call: "a trusted Bluetooth connection, like a
car", plus mirroring):** built. Bluetooth pairing with a PIN on both screens;
iPhone texts/contacts (imsg, MAP/PBAP), iPhone notifications (ancs-client,
ANCS), iPhone mirroring view-only (UxPlay, AirPlay), Android mirroring with
control (scrcpy). Phone menu in the top bar. Still to do: calls through the
computer (Bluetooth hands-free), backups over Wi-Fi triggered by the
Bluetooth "phone is near" signal, iPhone photo backup (libimobiledevice).

**What it does:** plug in or pair over Wi-Fi, "Trust this computer" confirmed
with the phone's passcode, then a checklist of what to sync: photos, videos,
documents, music, messages, contacts. After that it backs up by itself over
Wi-Fi while the phone charges at home. Only what changed is copied. Restore
by date. The phone shows in the Files sidebar.

**Free up phone space:** once something is safely backed up, the phone can
let go of the full-size copy and keep a small preview, like iCloud's
"Optimize Storage" but kept on your own computer. Tap the preview and the full
file comes back from the computer when you're at home (later, from anywhere
through the personal server). Never deletes anything that isn't confirmed
backed up in two places once a second destination exists.

**One sync engine, several destinations:**
1. This computer (first)
2. An external drive
3. The personal server (the portable server / Juice Box idea): set it once and
   phones and computers sync to it automatically whenever they're on the home
   network. The computer and the server keep each other in step, so either one
   can restore.

**Light by design:** runs only when there's a reason (phone plugged in or on
home Wi-Fi and charging), copies, then quits. No cloud, no account.

**Phones:** Android fully, through the XORA Hub app (and XORA's own phone OS
later). iPhone through libimobiledevice: trust prompt, backups, photos and
videos; music onto the iPhone stays locked by Apple, and "free up space" on
iPhone is limited to what Apple allows.

**Done when:** a phone pairs with its passcode, backs up photos automatically
overnight, a restore by date works, and freeing space never loses a file.

## Step 6 — Design phase: making it look like XORA
Once the functions work:
- **App icons:** XORA's own squircle icon set, drawn from scratch (no copying).
- **Fonts:** pick or commission a typeface that isn't San Francisco, plus the
  font-per-part Settings page.
- **Wallpapers:** the water theme, with day and night versions.
- **XORA's own apps:** Settings pages (glass levels, fonts), Store / Updates /
  Restore, and restyled Files.
- **Sounds:** soft water tones.
- **Restyle steps 1–4:** dock, Send sheet, Nearby, Handoff.

## Order and rough size
| Priority | Step | Size |
|---|---|---|
| 1 | Clean-up | small |
| 2 | Send menu + Save as | medium |
| 3 | Office essentials check | medium |
| 4 | Device sync, then personal server | large |
| 5 | XORA Nearby | large |
| 6 | Handoff (first version) | medium |
| 7 | Dock magnification (setting) | medium |
| 8 | Design phase | large, ongoing |
