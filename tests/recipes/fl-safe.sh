#!/bin/bash
# Saved work on ARM, as shipped: faster second start, and safe after a crash, a
# power cut or damage.   fl-safe.sh OUT
OUT="$1"; mkdir -p "$OUT" ~/Downloads ~/Music; W=/usr/libexec/xora/windows-apps; HERE=~/.local/share/xora/windows; BAD=0
sudo -n true 2>/dev/null && S=sudo; [[ -w /usr/libexec/xora ]] || echo "using $(sha256sum $W | cut -c1-12)"
ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
$W install | tail -1; F=~/Downloads/$(basename "$(curl -fsSLo /tmp/fl.exe -w '%{url_effective}' https://support.image-line.com/redirect/flstudio_win_installer)"); mv /tmp/fl.exe "$F"
timeout 1500 $W open "$F" /S; B="$HERE/apps/fl-studio"; I="$B/drive_c/Program Files/Image-Line/FL Studio 2026"
main() { xdotool search --onlyvisible --name 'FL Studio 2026' 2>/dev/null | head -1; }
saved() { find "$B/drive_c/users" -path '*DiskCache*' -name '*.foz' -printf '%s\n' 2>/dev/null | awk '{s+=$1} END{print int(s/1e6)}'; }
sealed() { [[ -s "$B/saved-work.json" ]]; }
open() { a=$(date +%s%N); $W run fl-studio 0 > /dev/null 2>&1 & J=$!; for _ in $(seq 600); do [[ -n "$(main)" ]] && break; sleep 0.1; done
  if [[ -n "$(main)" ]]; then w=$(( ($(date +%s%N) - a) / 1000000 )); else w=none; fi; sleep 25
  echo "OPEN $1: window $w ms, processor $(ps -eo cputimes,args | grep -i 'FL64.exe' | grep -v 'grep\|windows-apps' | awk '{s+=$1} END{print s}') s, saved $(saved) MB"; import -window root "$OUT/$1.png"; }
say() { echo "$*"; }
popups() { for _ in 1 2 3 4 5 6; do P="$(xdotool search --onlyvisible --name 'Problems loading|Welcome to FL|Song info|^Buy FL|^Warning|^Information|^Confirm' 2>/dev/null | tail -1)"; [[ -z "$P" ]] && return; say "closing: $(xdotool getwindowname "$P")"; xdotool windowfocus "$P"; sleep 1; xdotool key --clearmodifiers Escape; sleep 2; done; }
close() { xdotool mousemove 895 471 click 1; sleep 3; popups; xdotool windowfocus "$(main)"; sleep 1; xdotool key --clearmodifiers alt+F4; sleep 5; import -window root "$OUT/close-$1.png"
  for _ in $(seq 6); do pgrep -f FL64.exe > /dev/null || break; xdotool key n; sleep 4; done
  for _ in $(seq 60); do kill -0 $J 2>/dev/null || break; sleep 1; done; kill -0 $J 2>/dev/null && { echo "still open"; import -window root "$OUT/still-$1.png"; pkill -f FL64.exe; }; wait $J; echo "   closed with $?, crash lines: $(grep -c '^wine: Unhandled' "$B/last-run.log")"; }
R=1; open cold; close cold; sealed && ok "closing FL Studio seals the saved work ($(saved) MB)" || bad "no seal"
for i in 1 2 3; do open "warm$i"; close "warm$i"; done; sealed && ok "used and sealed again" || bad "seal after use"
open kill; sealed && bad "seal still there while open"; pkill -9 -f 'FL64.exe'; pkill -9 -f 'windows-apps run'; sleep 3; pkill -9 -f wineserver; pkill -9 -f '\.exe'; sleep 4
sealed && bad "sealed after a kill" || ok "a sudden stop leaves no seal"
open after-kill; [[ "$w" != none ]] && ok "opens after a sudden stop" || bad "doesn't open after a sudden stop"; close kill
Z="$(find "$B/drive_c/users" -name 'RWCacheDB*' ! -name '*idx*' -printf '%s %p\n' | sort -n | tail -1 | cut -d' ' -f2-)"
python3 - "$Z" <<'P'
import sys,os,random
random.seed(1); n=os.path.getsize(sys.argv[1])
with open(sys.argv[1],"r+b") as f:
    for _ in range(4000): f.seek(random.randrange(4096,n-64)); f.write(os.urandom(48))
P
open damaged; [[ "$w" != none ]] && ok "opens with damaged saved work" || bad "damaged saved work stops the app"; close damaged
BASS="$(find "$I/Data/System/Render tests" -iname 'boobass*.flp' | head -1)"
for i in 1 2; do rm -f ~/Music/b.*; cp "$BASS" ~/Music/b.flp; t=$SECONDS; timeout 400 $W run fl-studio 0 /R /Ewav ~/Music/b.flp > /dev/null 2>&1; echo "EXPORT $i: $((SECONDS-t)) s $(stat -c %s ~/Music/b.wav)"; done; [[ -s ~/Music/b.wav ]] && ok "exports" || bad export
$W remove fl-studio; [[ ! -e "$B" ]] && ok "removing the app removes its saved work" || bad remove
exit $BAD
