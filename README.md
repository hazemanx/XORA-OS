# XORA OS

A light, Mac-inspired operating system for creating and producing, built on
Linux. The same XORA runs on ARM computers and on Intel or AMD PCs. ARM is where
it's headed first.

> **Early test version.** Every download below passed a full robot test (start
> from USB, install, restart, make an account, sign in, reach the desktop), but
> on virtual computers. It hasn't been tried on real hardware yet. Installing
> erases the disk you choose, so use a spare computer.

## Download

| | For | Size | Get it |
|---|---|---|---|
| **XORA for ARM** | 64-bit ARM computers that start with UEFI | about 3 GB | [Newest ARM installers](https://github.com/hazemanx/XORA-OS/actions/workflows/iso-arm.yml?query=is%3Asuccess) |
| **XORA for PC** | Intel or AMD PCs from about 2013 on | about 4.4 GB | [Newest PC installers](https://github.com/hazemanx/XORA-OS/actions/workflows/iso.yml?query=is%3Asuccess) |

1. Sign in to GitHub and open the link for your computer.
2. Open the run at the top of the list and scroll down to **Artifacts**.
3. Download **XORA-OS-ARM.iso** or **XORA-OS-PC.iso**.

Only the newest installer that passed is kept, for up to 90 days.

## Install

1. Write the ISO to a USB drive of 8 GB or more with balenaEtcher or Fedora Media
   Writer. This erases the USB drive.
2. Restart the computer, open its start-up menu (often F12, F10, F9 or Esc) and
   pick the USB drive.
3. Choose **Try It First** or **Install XORA**. Nothing on the computer changes
   until you confirm the install.
4. Take out the USB drive, restart, and make your account.

You need 40 GB of disk space and 8 GB of memory to install comfortably. Macs with
a T2 chip or Apple silicon aren't supported.

## Where things stand

| Version | Status |
|---|---|
| ARM | Installs and reaches the desktop on a virtual computer. Next: a real board |
| PC (Intel and AMD) | Installs and reaches the desktop on a virtual computer. Next: a real PC |
| Older Intel Macs (2013 to 2017) | Paused |
| Phones | Later |

**Windows apps** are an optional download inside XORA. Tested so far: FL Studio
2026, Notepad++ and 7-Zip on both ARM and PC, and Ableton Live 12 opens and plays
on PC. FL Studio on ARM comes with the next ARM installer.

## What XORA is about

- **Light.** Every build is checked for size, memory and start-up time, and fails
  if it goes over the limit.
- **Yours.** No XORA account and no cloud needed.
- **Safe to update.** Updates wait for you, and you can go back to the version
  you had.

## In this repo

| Folder | What's in it |
|---|---|
| `build_files/` | Steps that build XORA, run in order |
| `system_files/` | Files that go into the system as they are |
| `hardware/` | What only one kind of computer needs |
| `installer/` | What turns XORA into an installer |
| `tests/` | The robot tests |
| `docs/` | Notes, including the full installer guide |

Work happens on these branches: `arm` (ARM), `screenshots` (PC) and `iso-arm` (the
ARM installer). `main` still holds an older version of the code.

Built with GitHub Actions from the
[Universal Blue image template](https://github.com/ublue-os/image-template), on
Fedora and KDE Plasma. License: see [LICENSE](LICENSE).
