# The XORA ISO

**What it is:** a USB drive made from it starts XORA right away, without
touching the computer. From there, "Install XORA" puts it on a disk. The copy
to install is on the USB, so installing needs no internet. Office and Mail
download on the first start.

## Get it and put it on a USB drive
1. Repo > Actions > **XORA ISO** > the newest green run > Artifacts >
   **XORA-OS-PC.iso** (needs a GitHub sign-in; kept 90 days).
2. A USB drive of 8 GB or more. Everything on it will be erased.
3. Write it with balenaEtcher or Fedora Media Writer (on Windows, Rufus works
   too: pick "DD image" when it asks).

## Start it
1. Plug it in and restart. Open the start-up menu: usually F12, F10, F9 or Esc
   on a PC, hold Option on an Intel Mac.
2. Pick the USB drive. Secure Boot can stay on.
3. "Try It First" or "Install XORA". Installing erases the disk you choose;
   nothing changes before you confirm.
4. Unplug the USB, restart, make your account.

Needs a 64-bit Intel or AMD PC that starts the modern way (UEFI: about 2013 and
later), 4 GB of memory to run (8 GB to install comfortably) and 40 GB of disk.
NVIDIA cards use the open driver; Macs with a T2 chip aren't supported.

## How it's made
`installer/` turns the XORA image into a live system, Titanoboa packs it into
an ISO (`.github/workflows/iso.yml`), and `tests/iso/run.sh` uses it on a
pretend PC with Secure Boot on: start from USB, open the installer, install,
unplug, start, make an account. Only if all of that works does the same system
become `xora-os-pc:preview`, which installed computers update from.
Nothing in `installer/` ends up on an installed computer.
