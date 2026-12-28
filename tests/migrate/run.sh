#!/bin/bash
# Tries Migration's helper on pretend drives, on this machine.  run.sh OUTDIR
set -uo pipefail
cd "$(dirname "$0")/../.."; OUT="$1"; mkdir -p "${OUT}"; BAD=0; T="$(mktemp -d)"
export XORA_OLD_APPS="${PWD}/system_files/usr/share/xora/old-apps.json" XDG_RUNTIME_DIR="${T}"
M="${PWD}/system_files/usr/libexec/xora/migrate"; A="$(uname -m)"
ok() { grep -qF -- "$2" <<< "$3" && echo "PASS  $1" || { echo "FAIL  $1: $3"; BAD=1; }; }
m() { sudo -E "${M}" "$@"; }
echo "== What kind of file"
G=https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.9.9
for f in npp.8.9.9.portable.x64.zip npp.8.9.9.portable.arm64.zip npp.8.9.9.portable.zip; do curl -fsSL --retry 5 -o "${T}/a.zip" "${G}/${f}" && unzip -qoj "${T}/a.zip" notepad++.exe -d "${T}/${f}"; done
curl -fsSL --retry 5 -o "${T}/7z.msi" https://github.com/ip7z/7zip/releases/download/24.09/7z2409-x64.msi
curl -fsSL --retry 5 -o "${T}/mac.dmg" https://github.com/rxhanson/Rectangle/releases/download/v0.80/Rectangle0.80.dmg
cp /bin/ls "${T}/ls"; printf 'hello' > "${T}/renamed.exe"; head -c 200 "${T}/npp.8.9.9.portable.x64.zip/notepad++.exe" > "${T}/cut.exe"
python3 - "${T}" <<'PY'
import struct, sys
t = sys.argv[1]
open(t + "/mac-app", "wb").write(struct.pack(">II", 0xCAFEBABE, 2) + struct.pack(">5I", 0x01000007, 3, 4096, 1, 12) + struct.pack(">5I", 0x0100000C, 0, 8192, 1, 14) + b"\0" * 600)
open(t + "/x.class", "wb").write(struct.pack(">IHH", 0xCAFEBABE, 0, 65) + b"\0" * 600)
open(t + "/ape.com", "wb").write(b"MZqFpD='\n" + b"\0" * 600)
open(t + "/other-elf", "wb").write(b"\x7fELF\x02\x01\x01" + b"\0" * 9 + struct.pack("<HH", 2, 62 if open("/proc/self/exe", "rb").read(20)[18] == 183 else 183) + b"\0" * 600)
PY
ok "a real Windows app (Intel)" '"system": "Windows", "cpu": ["x86_64"], "kind": "program", "group": "untested"' "$("${M}" identify "${T}/npp.8.9.9.portable.x64.zip/notepad++.exe")"
ok "a real Windows app (32-bit)" '"cpu": ["i386"]' "$("${M}" identify "${T}/npp.8.9.9.portable.zip/notepad++.exe")"
ok "a real Windows app (ARM)" "$([[ $A == aarch64 ]] && echo '"group": "untested"' || echo 'Get the Intel version')" "$("${M}" identify "${T}/npp.8.9.9.portable.arm64.zip/notepad++.exe")"
ok "a real Windows installer (.msi)" '"system": "Windows", "cpu": [], "kind": "installer"' "$("${M}" identify "${T}/7z.msi")"
ok "a real Mac download (.dmg)" '"system": "Mac", "cpu": [], "kind": "disk image", "group": "no"' "$("${M}" identify "${T}/mac.dmg")"
ok "a Mac app for both chips" '"cpu": ["arm64", "x86_64"]' "$("${M}" identify "${T}/mac-app")"
ok "a Java file isn't a Mac app" '"kind": "unknown"' "$("${M}" identify "${T}/x.class")"
ok "this computer's own program" 'run here directly' "$("${M}" identify "${T}/ls")"
ok "a Linux app for the other chip" '"group": "no"' "$("${M}" identify "${T}/other-elf")"
ok "a portable APE isn't a Windows app" '"system": "any"' "$("${M}" identify "${T}/ape.com")"
ok "a text file named .exe" "can't tell what this is" "$("${M}" identify "${T}/renamed.exe")"
ok "a broken download" '"group": "no"' "$("${M}" identify "${T}/cut.exe")"

echo "== A Windows drive"
bash tests/migrate/make-pc.sh "${T}/pc.img"; B="$(sha256sum < "${T}/pc.img")"
L="$(sudo losetup -f --show "${T}/pc.img")"; sudo udevadm settle; sleep 2
ok "finds the drive" '"kind": "Windows drive"' "$(m drives)"
m look "${L}" | tee "${OUT}/look.txt"; m status > "${OUT}/status.json"; python3 tests/migrate/expect.py "${OUT}/status.json" "${A}" || BAD=1
echo "== What they can't live without"
t() { m need "$1" "$2" | python3 -c 'import json,sys; d=json.load(sys.stdin); h=d["report"]["headline"] if d["ok"] else d; print(h.get("state"), "|", h.get("title"), "|", h.get("say") or h.get("message"))'; }
ok "asks first" '"state": "ask"' "$(m status)"
ok "7-Zip alone, but a file is only in OneDrive" "wait | Almost" "$(t 7-Zip on)"
ok "an app that is different here" "wait | Almost" "$(t WhatsApp on)"
ok "an app XORA never tried" "Bob's Inventory, and XORA hasn't tested it" "$(t "Bob's Inventory" on)"
ok "one app that won't work beats everything" "no | Don't switch yet | You said you need QuickBooks Desktop" "$(t "QuickBooks Desktop" on)"
ok "an app that isn't there" "isn't in the report" "$(t Nothing on)"
t "Bob's Inventory" off > /dev/null
ok "taking it back works" "wait | Almost" "$(t "QuickBooks Desktop" off)"
m need "QuickBooks Desktop" on > /dev/null
ok "closes the drive again" "none" "$(findmnt "${L}" || echo none)"
ok "saves the report" "XORA report.html" "$(m save "${T}/saved")"; cp "${T}/saved/XORA report.html" "${OUT}/report.html"
ok "the saved report says it too" "<h2>Don&#x27;t switch yet</h2>" "$(cat "${OUT}/report.html")"
sudo losetup -d "${L}"; sync
ok "the drive is byte for byte the same" "${B}" "$(sha256sum < "${T}/pc.img")"

echo "== A drive locked with BitLocker"
git clone -q --depth 1 --filter=blob:none --sparse https://github.com/mbroz/cryptsetup "${T}/cs" && git -C "${T}/cs" sparse-checkout set tests
mkdir "${T}/bl"; tar xf "${T}/cs/tests/bitlk-images.tar.xz" -C "${T}/bl" --strip-components=1
conf() { sed -n "/^\[bitlk-aes-xts-128\]/,/^\[/s/^$1=//p" "${T}/bl/images.conf" | head -1; }
L="$(sudo losetup -f --show "${T}/bl/bitlk-aes-xts-128.img")"; sudo udevadm settle; sleep 2
ok "sees that it's locked" '"locked": true' "$(m drives)"
ok "a wrong key is refused" "didn't open the drive" "$(echo 111111-111111-111111-111111-111111-111111-111111-111111 | m unlock "${L}" 2> /dev/null)"
U="$(conf RP | tr -d '-' | m unlock "${L}")"; ok "the recovery key opens it, typed without dashes" '"ok": true' "${U}"
D="$(sed -n 's/.*"dev": "\([^"]*\)".*/\1/p' <<< "${U}")"
# (cryptsetup's sample is only an outside: what's in it is scrambled on purpose.)
ok "and there's a Windows drive inside" "NTFS" "$(sudo head -c 11 "${D}" | tail -c 8)"
ok "a drive that can't be read says so" "couldn't open that drive" "$(m look "${D}" 2> /dev/null)"
sudo udisksctl lock -b "${L}" > /dev/null; sudo losetup -d "${L}"

echo "== A Mac folder"
mkdir -p "${T}/mac/Applications/"{"Final Cut Pro","Safari","Figma","Odd Thing"}.app/Contents "${T}/mac/Users/ana/Music/Song.logicx" "${T}/mac/Users/ana/Library/x"
echo hi > "${T}/mac/Users/ana/notes.txt"; echo hi > "${T}/mac/Users/ana/Library/x/skip.txt"
"${M}" look "${T}/mac" > /dev/null 2>&1 || m look "${T}/mac" > /dev/null; J="$(m status)"
ok "knows it's a Mac" '"system": "Mac"' "${J}"
ok "says Final Cut needs a Mac" '{"name": "Final Cut Pro", "group": "no"' "${J}"
ok "a Mac with an app that works" "ready | You're ready to move" "$("${M}" need Safari on > /dev/null 2>&1 || m need Safari on > /dev/null; m status | python3 -c 'import json,sys; h=json.load(sys.stdin)["report"]["headline"]; print(h["state"], "|", h["title"])')"
ok "finds a Logic project" '{"app": "Logic Pro", "count": 1' "${J}"
echo "== This computer"; "${M}" machine | tee "${OUT}/machine.json"
sudo rm -rf "${T}"; exit "${BAD}"
