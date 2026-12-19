# XORA OS: next phase plan — Dock, Send & Handoff, AirDrop-style sharing

> Planned 2026-12-19. Functionality first; XORA's own look (icons, fonts,
> wallpapers, apps) comes after, in the design phase at the end.
> Works with `claude/xora-os-plan.md` (master plan) and
> `claude/xora-os-handoff.md` (where we left off).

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

## Step 5 — Phone sync (the core of XORA Hub)
As discussed: plug in or pair over Wi-Fi, "Trust this computer" confirmed
with the phone's passcode, a checklist of what to back up, automatic backups
over Wi-Fi while charging, restore by date, and the phone shows in the Files
sidebar. Android fully; iPhone through libimobiledevice (no music to iPhone).
Detailed plan when steps 1–3 work.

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
| Step | Size |
|---|---|
| 0 Clean-up | small |
| 1 Dock magnification | medium (route test first) |
| 2 Send menu + Save as | medium |
| 3 XORA Nearby | large |
| 4 Handoff (first version) | medium |
| 5 Phone sync | large |
| 6 Design phase | large, ongoing |
