# XORA Drive: build spec, version 1

For Claude Code, working in `hazemanx/xora-os`. Save this file as `docs/XORA-DRIVE.md`.
Written 2027-01-01 against branch `arm` at `47d3126`. Re-check anything here that the code has since changed.

## What we're building

Every XORA computer can share a drive with the owner's other XORA computers. Plug in a drive, turn on one switch, and it shows up in Files on the other computer. No account, no address to type, no cloud.

It's a feature of XORA OS, not a separate product. A laptop with a cheap SSD, a big XORA desktop and the Juice Box all run this same code.

**Version 1 is done when:** two XORA computers on the same Wi-Fi pair in under a minute, and one plays a video from the other's drive without anyone typing an address.

### In version 1
1. Trusted Devices
2. Share this drive
3. XORA Drive in the Files sidebar
4. Safe unplug
5. Stay awake while sharing

### Not in version 1. Don't start these
Access away from home, sync, phone apps, photo backup, calendar and contacts, more than one person, discs, a web page, Nextcloud, encrypting or erasing the shared drive.

## Working rules

- Read `docs/HANDOFF.md`, `docs/PHASE-NEXT.md` and `budget.json` first.
- Branch `xora-shared-drive` from `arm`. Never push to `arm` or `main`: a passing push to `arm` publishes `xora-os-arm:preview`, which ARM computers update from. T decides when to merge.
- This must not delay drive lock or the Dell beta.
- One stage at a time. Each has a test that must pass. Stop after each stage and tell T the result in plain words.
- Plain words on every screen. No "mount", "certificate", "fingerprint", "SFTP" or "server".
- Nothing runs while sharing is off: no service, timer, open port or sign-in script.

### Names
Branch `drive-lock` already uses `drive`, `xora-drive` and `os.xora.drive.policy` for locking the computer's own drive. Don't reuse them.

| Thing | Name |
|---|---|
| What people see | XORA Drive, Trusted Devices |
| Helper | `/usr/libexec/xora/shared-drive` |
| User service | `xora-shared-drive.service` |
| Pages in the XORA window | `shared` (`SharedPage.qml`), `devices` (`DevicesPage.qml`) |
| Settings | `~/.config/xora/shared-drive/` |
| This computer's identity | `~/.config/xora/device/` |

## What already exists

| Already there | Use it for |
|---|---|
| `system_files/usr/libexec/xora/nearby` | The pattern to follow: Python standard library only, JSON answers, a control socket only the user can open, `systemd-run`, finding devices without avahi (XORA keeps avahi off) |
| `drives()` and `mount()` in `backup` | Listing external drives and recognising one by its UUID. Move both to a small shared file instead of copying them, and run `tests/care.sh` after |
| `sshfs`, added in `10-packages.sh` | Showing the remote drive as a normal folder |
| `build_files/hub` | The two new pages. Also needs `hub.qrc`, the `pages` list, the `allowed` helpers list and the `launcher` map |
| `build_files/58-nearby.sh` | The pattern for the firewall entry |
| `tests/nearby.sh` | The pattern for testing two pretend computers on one machine |

## How it works

```
Computer A (has the drive)                  Computer B
external drive                              Files sidebar: "XORA Drive"
  └ locked-down file helper                   └ sshfs, as a normal folder
      └ shared-drive service  ── TLS 1.3 ──  shared-drive connection
                            each checks the other
```

**File helper on A:** OpenSSH's `sftp-server`, one per connection, talking over its input and output. We do **not** turn on SSH logins. It runs inside `bwrap` with only the shared folder and the system files it needs: no home folder, no network. `sftp-server` can't limit itself to one folder, so `bwrap` is the wall. Links inside the drive that point elsewhere then lead nowhere.

**On B:** `sshfs -o passive` speaks over its input and output, and our helper joins that to the secure connection. Any app can then open files normally, including skipping around in a video.

**Why this route:** it should need no new packages. Stage 0 proves it. If it fails, the fallback is `rclone serve webdav` inside the same `bwrap` wall, behind the same connection. That adds a package, so ask T first.

**Port:** 53340, TCP for files and pairing, UDP for finding devices. (53317 to 53323 are Nearby's, and `tests/localsend.sh` uses 53330.) Check it's free in the image.

---

## Stage 0: prove the route

On a throwaway branch, in both the PC and ARM images:
1. Are `sftp-server`, `bwrap`, `sshfs` and `fusermount3` there? Which package owns each? `80-lighter.sh` must not remove them later. Add all four to `tests/arm-check.sh`.
2. Join `sshfs -o passive` to `sftp-server` inside `bwrap`, over a TLS connection made by Python.
3. Measure copy speed for a 2 GB file, jumping around in a video, and memory on both sides.
4. Repeat on an enforcing SELinux system, started as a user service. This is the likeliest thing to break.

**Pass:** it works on both chips. Copying runs at 60 MB/s or better on a wired gigabit link, or the report says which part is the limit. Python's TLS is the first suspect.

### Stage 0 result, 2027-01-01 (throwaway branch `xora-shared-drive-proof`, `tests/shared-proof`)

**Passed on PC and ARM**, in a container and on a full XORA system (virtual) with SELinux enforcing, started as a user service.
- All four programs are in both images already; no new packages. `openssh-server` owns `sftp-server` and nothing else needs it, so a trim could remove it: `tests/arm-check.sh` now guards all four.
- Both ends on one virtual PC: reads 448 MB/s, writes 209 MB/s. A gigabit cable tops out near 117, so the cable should be the limit there, not Python's TLS. Not yet measured over a real cable.
- ARM: reads 383 MB/s and writes 488 MB/s on a real ARM processor, in the container. The full ARM system is emulated, so its 4 MB/s says nothing about real speed; it was checked for correctness only.
- Jumping around: 8 ms for 1 MB from a random place. Video jumps work.
- Memory with one device connected: 30 MB sharing side, 23 MB plus 10 MB for `sshfs` on the other.
- Look only, a hidden `XORA Backup`, strangers and a wrong computer: all refused. `sshfs` won't follow a link that leaves the drive.
- Two things the code must do: give the helper a one-line `/etc/passwd` inside the wall (`sftp-server` stops without one), and use one loop per connection (a TLS connection can't be read and written from two threads at once).

## Stage 1: Trusted Devices

**Identity.** Make an Ed25519 key and certificate with `openssl` the first time it's needed. Folder 0700, key 0600. Don't reuse Nearby's: that one is announced to everyone on the network. Leave this folder out of Backups and Migration, or two computers end up with the same identity.

**Pairing**
1. On A: Trusted Devices > Add a Device. A can be found for 5 minutes, or until the window closes.
2. On B: Add a Device, then pick A from the list.
3. Both screens show the same six digits. Each person taps **They Match** or **They Don't**.
4. Both save the other's certificate, name and date. Nothing is saved unless both sides agreed.

The digits must prove that nobody is sitting in the middle. Don't send a code over the unchecked connection, and don't let only one side confirm. Do this:
- The two sides exchange certificates.
- A sends `SHA-256(nonceA + certA + certB)`. B replies with `nonceB`. Then A sends `nonceA`, and B checks it against the first message.
- Both work out the digits from `SHA-256("xora-pair-1" + certA + certB + nonceA + nonceB)`.
- Nonces are 32 random bytes and used once. Three failed tries closes pairing. Only one pairing runs at a time.
- Before showing "Paired", connect once the normal way. That proves each side really holds its key.

**Every later connection**
- TLS 1.3 only. Both sides show their certificate.
- The sharing side uses `CERT_REQUIRED` with only trusted certificates loaded, plus `VERIFY_X509_PARTIAL_CHAIN`. Then compare the exact certificate against the list as well.
- The other side compares A's exact certificate with the one it saved, before sending anything.
- Tried on 2027-01-01 with OpenSSL 3.5 in Python: a trusted device gets in. A stranger, a device with no certificate and a removed device are all refused, and a wrong server is noticed.
- Pairing uses a separate listener that can never reach files.

**Remove a device:** cuts its open connections right away and refuses new ones.

**Pass**
- Two pretend computers pair, and both lists show it.
- A pretend attacker in the middle produces different digits on each screen.
- "They Don't" on either side leaves both lists unchanged.
- A removed device loses access within 2 seconds, even during a copy.

## Stage 2: Share this drive

**The page:** pick a drive or a folder on it, then one switch: **Share with my trusted devices**. Show free space and who's connected.

- Nothing is erased, formatted or moved.
- External drives only in version 1. Remember the drive by UUID, never by path.
- **Look only** by default. A second switch, **Let my devices add and change files**, turns on writing.
- Always hide `XORA Backup` at the top of the drive, from looking and writing, using the `bwrap` wall. Otherwise another computer could damage the owner's backups. Refuse to share that folder itself, or anything inside it.
- Off by default. The service is enabled only while the switch is on, and `systemctl --user` must show nothing of ours when it's off.
- Share only on the network where it was turned on, remembered by its NetworkManager connection. On any other network, stop listening and ask. A laptop must not offer its drive at a café.
- Refuse connections from outside the local network.
- Open the port in the firewall, but never count on the firewall for safety.

**Pass**
- A trusted computer lists, reads and, when allowed, writes.
- `../`, full paths and links pointing outside can't leave the shared folder.
- Writing is refused in Look only.
- `XORA Backup` can't be seen or opened.
- With sharing off, every number in `budget.json` is unchanged.

## Stage 3: XORA Drive in Files

- The drive appears in the Files sidebar under its own name ("T's Desktop: Samsung T7") once its computer is in reach. Clicking opens it.
- Connect when it's opened, not at sign-in. Disconnect after 10 idle minutes with no open files.
- Mount under `$XDG_RUNTIME_DIR/xora-shared-drive/`, never in the home folder. Backups, search and Migration would otherwise crawl the whole remote drive.
- To find A, try its last address, then ask the network. Accept an answer only from the trusted certificate.
- Some networks stop devices from seeing each other. Say so plainly, and offer "Enter its address" as the last resort.

**The trap: Files freezing.** sshfs waits forever by default when the other computer disappears, and that can hang every app touching the folder. Our connection needs its own heartbeat: after 10 seconds without an answer, end `sshfs`, detach the folder with `fusermount3 -uz`, and say "T's Desktop isn't reachable."

**Deleting:** find out what Files does with Trash on this folder. If deleted files can't go to a trash on the drive, the question must say they'll be gone for good.

**Pass**
- A video plays and skips around.
- Cut the network during a copy: Files still answers within 15 seconds, and the unfinished copy isn't shown as complete.
- Names with accents, emoji and 200 characters survive the trip. A 5 GB file arrives identical.

## Stage 4: Safe unplug

- Notice the drive leaving by waiting on mount changes (`/proc/self/mountinfo` with `poll`), not by checking over and over.
- When it goes: end every file helper, stop sharing and tell both computers, "The drive was unplugged."
- **Never write to the empty folder left behind.** Before every connection, check that the mounted drive's UUID is the chosen one.
- When it comes back, sharing continues by itself.
- Add **Stop Sharing and Eject**: finish writing, close connections, then eject.
- While devices can write, push finished files to the drive at least every 5 seconds.

**What we can honestly promise:** pulling a drive mid-copy loses the file being copied. Files that finished more than 10 seconds earlier must be intact. We can't promise the last few seconds, because the drive may still be holding them. Say "Eject first" on the page.

**Pass**
- Pull the drive 20 times during copies. Every file finished more than 10 seconds before is identical.
- Nothing is ever written to the computer's own disk in its place.
- Virtual pulls first, then a real drive, on exFAT, ext4 and Btrfs.

## Stage 5: Stay awake while sharing

- While sharing is on **and plugged into power**, the computer doesn't fall asleep from sitting idle. The screen still turns off and locks.
- On battery it sleeps as usual.
- Block only idle sleep. Choosing Sleep still works.
- `35-power.sh` makes closing the lid sleep, even on power. Keep that, and say on the page: "Keep the lid open, or connect a screen."
- Use the system's own request for this, so it ends by itself if our service stops.

**Pass:** on power, still sharing after twice the sleep time. On battery, it sleeps. With sharing off, no request is left behind.

---

## Limits

| | Limit |
|---|---|
| Sharing off | No process, no port, no change to any `budget.json` number |
| Sharing on, nobody connected | 30 MB of memory, about 0% processor |
| Each connected device | 15 MB more on the sharing side |
| Added to the system | Under 2 MB, no new packages |

These are targets, not measurements. Report the real numbers after Stage 2.

## Tests

- `tests/shared-drive.sh`: two pretend computers, with a hostile one on the same network. Copy the shape of `tests/nearby.sh`.
- `.github/workflows/shared-drive.yml`: Intel and ARM, runs on this branch, publishes nothing. Folder mounting needs extra rights in a container. If it can't run there, test that part in the virtual computer and say so.
- Add both pages to `tests/hub.sh` and check the pictures.
- Before any merge: two real computers on real home Wi-Fi.

## Known limits of version 1

- Sharing starts after someone signs in. After a power cut, a home computer with a locked drive waits for its password. That has to be solved before the XORA desktop or Juice Box.
- If two computers edit the same file, the last save wins. "Keep both" comes with sync.
- The computer with the drive has to be on. Waking it over the network is a good version 2 item.
- The shared drive isn't encrypted by this feature. Someone who steals it can read it.

## Later, in this order

1. Away from home. Trusted Devices is built so this can reuse the same identities. Compare iroh and NetBird then.
2. Keep both versions, then sync.
3. A small app for iPhone, Android, Mac and Windows.
4. Photos from phones.
5. Discs, music CDs first. No copying of protected movies without legal advice.

## Questions for T

Nothing here blocks Stage 0 or 1.
1. Is **Look only** the right starting point, or should devices be able to change files from the start?
2. Is it clear enough to have **Drive Lock** and **XORA Drive** in the same sidebar?
3. Which two real computers will be used for the last test?
