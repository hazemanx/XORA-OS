#!/bin/bash
# Saving the translator's work on ARM: what does it gain, how big does it get,
# and what happens when the saved file is damaged?   fl-cache.sh OUT
OUT="$1"; mkdir -p "$OUT" ~/Downloads ~/Music; W=/usr/libexec/xora/windows-apps; HERE=~/.local/share/xora/windows
$W install | tail -1; S=~/Downloads/$(basename "$(curl -fsSLo /tmp/fl.exe -w '%{url_effective}' https://support.image-line.com/redirect/flstudio_win_installer)"); mv /tmp/fl.exe "$S"
timeout 1500 $W open "$S" /S; B="$HERE/apps/fl-studio"; D="$B/drive_c"; I="$D/Program Files/Image-Line/FL Studio 2026"
SONG="$(find "$I/Data/Demo projects" -name '*Harmless Galactic.flp' | head -1)"; BASS="$(find "$I/Data/System/Render tests" -iname 'boobass*.flp' | head -1)"; ls -l "$SONG" "$BASS"
main() { xdotool search --onlyvisible --name 'FL Studio 2026' 2>/dev/null | head -1; }
stop() { pkill -f 'FL64.exe'; for _ in $(seq 40); do pgrep -f 'wineserver|FL64' > /dev/null || break; sleep 0.5; done; pkill -f wineserver; sleep 2; }
now() { date +%s.%N; }
files() { find "$D" "$B" -xdev \( -iname '*CacheDB*' -o -iname '*.foz' -o -path '*DiskCache*' \) -type f -printf '%s %p\n' 2>/dev/null | sort -u | sed "s|$HERE||"; }
open() { local n="$1" a; shift; a=$(now); env "$@" $W run fl-studio 0 > /dev/null 2>&1 & local j=$!
  for _ in $(seq 600); do [[ -n "$(main)" ]] && break; sleep 0.1; done; [[ -n "$(main)" ]] && w=$(echo "$(now) - $a" | bc) || w=none
  sleep 25; r=$(ps -eo rss,args | grep -iE 'FL64|wineserver' | grep -v 'grep\|windows-apps' | awk '{s+=$1} END{print int(s/1024)}'); c=$(ps -eo cputimes,args | grep -i 'FL64.exe' | grep -v 'grep\|windows-apps' | awk '{s+=$1} END{print s}')
  import -window root "$OUT/$n.png"; echo "OPEN $n: window $w s, memory $r MB, processor time after 25 s: $c s"; stop; wait $j 2>/dev/null; }
export_() { local n="$1" a; shift; rm -f ~/Music/b.*; cp "$BASS" ~/Music/b.flp; a=$(now); env "$@" timeout 400 $W run fl-studio 0 /R /Ewav ~/Music/b.flp > /dev/null 2>&1
  echo "EXPORT $n: $(echo "$(now) - $a" | bc) s, $(stat -c %s ~/Music/b.wav) bytes, $(sox ~/Music/b.wav -n stat 2>&1 | awk '/RMS.*amp/{print $3}')"; stop; }
long() { local n="$1"; shift; rm -f ~/Music/l.*; cp "$SONG" ~/Music/l.flp; chmod u+w ~/Music/l.flp; env "$@" timeout -s KILL 150 $W run fl-studio 0 /R /Ewav ~/Music/l.flp > /dev/null 2>&1 & sleep 145; echo "LONG $n: $(($(stat -c %s ~/Music/l.wav 2>/dev/null || echo 0) / 1000)) kB of song in 145 s"; sleep 6; stop; }
command -v bc > /dev/null || bc() { python3 -c "print(round(eval(input()),2))"; }
C=(FEX_DISKCACHE=1)
open first A=1; for i in 1 2 3; do open "off$i" A=1; done; for i in 1 2; do export_ "off$i" A=1; done; long off A=1
open on-cold "${C[@]}"; files; for i in 1 2 3; do open "on$i" "${C[@]}"; done; for i in 1 2 3; do export_ "on$i" "${C[@]}"; done; long on1 "${C[@]}"; long on2 "${C[@]}"; files
open noanon "${C[@]}" FEX_DISKCACHEANONCACHING=0; long off2 A=1
echo "=== damage: 4,000 spots changed in the saved work"
F="$(find "$D" "$B" -xdev -iname '*RWCacheDB*' -type f -printf '%s %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"; echo "$F" | sed "s|$HERE||"
python3 - "$F" <<'P'
import sys,os,random
random.seed(1); n=os.path.getsize(sys.argv[1])
with open(sys.argv[1],"r+b") as f:
    for _ in range(4000): f.seek(random.randrange(4096,n-64)); f.write(os.urandom(48))
P
open damaged "${C[@]}"; export_ damaged "${C[@]}"; tail -5 "$B/last-run.log"
exit 0
