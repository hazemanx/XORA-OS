#!/bin/bash
# Runs as an ordinary person, on a XORA system. $1: words that say where we are.
set -u; here="$(cd "$(dirname "$0")" && pwd)"; L="$here/link.py"; W="$(mktemp -d -p /var/tmp)"; BAD=0; P=53340
ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
echo "== $1: $(uname -m), $(nproc) processors, $(getenforce 2> /dev/null || echo 'no SELinux'), $(cat /proc/self/attr/current 2> /dev/null | tr -d '\0')"
for s in a b x; do mkdir -p "$W/$s"; openssl req -x509 -newkey ed25519 -nodes -days 3650 -subj "/CN=$s" -keyout "$W/$s/key.pem" -out "$W/$s/cert.pem" 2> /dev/null; done
D="${DRIVE:-$W/drive}"; mkdir -p "$D/XORA Backup" "$W/m"; echo secret > "$D/XORA Backup/s"; ln -s /etc/hostname "$D/sneaky"; ln -s "$HOME" "$D/sneaky home"
head -c "${SIZE:-2000}M" /dev/urandom > "$D/big file.bin"; echo hi > "$D/ünï 😀.txt"
go() { systemd-run --user --quiet --collect --unit="$1" "${@:2}"; }      # as the real thing will: a user service
if ! systemctl --user is-system-running > /dev/null 2>&1 && [[ -z "${XDG_RUNTIME_DIR:-}" ]]; then go() { local u="$1"; shift; setsid "$@" > "$W/$u.log" 2>&1 & }; echo "(no user services here, started directly)"; fi
stopall() { pkill -f "$L" ; sleep 2; fusermount3 -uz "$W/m" 2> /dev/null; }
up() { local i; for i in $(seq 100); do mountpoint -q "$W/m" && [[ -e "$W/m/big file.bin" ]] && return 0; sleep 0.3; done; return 1; }
go xsd-a python3 "$L" share $P "$D" "$W/a" "$W/b/cert.pem"; sleep 3
go xsd-b python3 "$L" open 127.0.0.1 $P "$W/m" "$W/b" "$W/a/cert.pem"
up && ok "the drive opens as a normal folder" || { bad "it never opened"; cat "$W"/*.log 2> /dev/null; journalctl --user -u xsd-a -u xsd-b --no-pager 2> /dev/null | tail -30; echo "VARS $W"; exit 1; }
[[ "$(cat "$W/m/ünï 😀.txt")" == hi ]] && ok "odd names work" || bad "odd names"
[[ -z "$(ls -A "$W/m/XORA Backup" 2> /dev/null)" ]] && ok "XORA Backup looks empty" || bad "XORA Backup can be seen"
cat "$W/m/sneaky home/.bashrc" > /dev/null 2>&1; r="$(python3 - "$W" <<'PY'
import os, sys
m = sys.argv[1] + "/m"
# What a stranger's own program would ask for, past sshfs: links are followed on the sharing side only inside the wall.
print(os.readlink(m + "/sneaky"))
PY
)"; echo "      a link that leaves says: $r"
echo x > "$W/m/new.txt" 2> /dev/null && bad "wrote in Look only" || ok "can't write in Look only"
t() { python3 - "$@" <<'PY'
import sys, time, os
p, n = sys.argv[1], 0; t = time.time()
with open(p, "rb", 0) as f:
    while d := f.read(1 << 20): n += len(d)
s = time.time() - t; print(f"{n/1e6/s:.0f}")
PY
}
R="$(t "$W/m/big file.bin")"; echo "speed read $R MB/s"
cmp "$D/big file.bin" "$W/m/big file.bin" && ok "${SIZE:-2000} MB arrives identical" || bad "the copy differs"
python3 - "$W/m/big file.bin" <<'PY'
import os, random, sys, time
f = os.open(sys.argv[1], os.O_RDONLY); n = os.fstat(f).st_size; os.posix_fadvise(f, 0, 0, os.POSIX_FADV_DONTNEED); ts = []
for _ in range(100):
    t = time.time(); os.pread(f, 1 << 20, random.randrange(n - (1 << 20))); ts.append(time.time() - t)
ts.sort(); print(f"jumping around: 1 MB from a random place takes {ts[50]*1000:.0f} ms, slowest {ts[-1]*1000:.0f} ms")
PY
if command -v ffmpeg > /dev/null; then ffmpeg -loglevel error -y -f lavfi -i testsrc2=s=1280x720:r=30 -t 120 -c:v libx264 -preset ultrafast -b:v 8M "$D/v.mp4" 2>&1 | head -3
  s=$(date +%s%N); g=1; for at in 90 10 60 110 30; do ffmpeg -loglevel error -y -ss $at -i "$W/m/v.mp4" -frames:v 1 "$W/f$at.png" 2>&1 | head -2; [[ -s "$W/f$at.png" ]] || g=0; done
  [[ $g == 1 ]] && ok "a video skips around, $(( ($(date +%s%N) - s) / 5000000 )) ms a jump with starting the player" || bad "video skipping"; fi
for who in "share" "open"; do for p in $(pgrep -f "$L $who"); do awk -v w="$who" '/^Pss:/{print "memory", w, "side, our part:", int($2/1024), "MB"}' /proc/$p/smaps_rollup 2> /dev/null; done; done
for n in sftp-server sshfs; do for p in $(pgrep -x $n); do awk -v w="$n" '/^Pss:/{print "memory", w":", int($2/1024), "MB"}' /proc/$p/smaps_rollup 2> /dev/null; done; done
# A stranger, and someone with no certificate.
timeout 20 python3 "$L" open 127.0.0.1 $P "$W/x" "$W/x" "$W/a/cert.pem" > /dev/null 2>&1; mountpoint -q "$W/x" && bad "a stranger got in" || ok "a stranger is refused"
timeout 20 python3 "$L" open 127.0.0.1 $P "$W/x" "$W/b" "$W/x/cert.pem" > /dev/null 2>&1; mountpoint -q "$W/x" && bad "trusted the wrong computer" || ok "the wrong computer is noticed"
stopall; for u in xsd-a xsd-b; do systemctl --user stop $u 2> /dev/null; done
go xsd-c python3 "$L" share $P "$D" "$W/a" "$W/b/cert.pem" write; sleep 3
go xsd-d python3 "$L" open 127.0.0.1 $P "$W/m" "$W/b" "$W/a/cert.pem"
if up; then s=$(date +%s%N); cp "$D/big file.bin" "$W/m/back.bin" && sync -f "$W/m/back.bin"; echo "speed write $(( ${SIZE:-2000} * 1048 * 1000 / (($(date +%s%N) - s) / 1000000) / 1000 )) MB/s"
  cmp "$D/big file.bin" "$D/back.bin" && ok "writing works when allowed, identical" || bad "writing"
  echo x > "$W/m/XORA Backup/new" 2> /dev/null; [[ -e "$D/XORA Backup/new" ]] && bad "wrote into XORA Backup" || ok "can't write into XORA Backup"
else bad "didn't open with writing on"; fi
stopall; systemctl --user stop xsd-c xsd-d 2> /dev/null; rm -rf "$W"; exit $BAD
