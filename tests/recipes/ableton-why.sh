#!/bin/bash
# Ableton Live: which songs open and play, and is the window drawn right?
#   ableton-why.sh OUT      (ENGINE=usual or a recipe engine)
set -uo pipefail
OUT="$1"; mkdir -p "$OUT" ~/Downloads; W=/usr/libexec/xora/windows-apps; HERE=~/.local/share/xora/windows
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }; say() { echo "$(date +%T) $*"; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null; }
wins() { for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do echo "   $(xdotool getwindowname "$w") | $(xdotool getwindowgeometry --shell "$w" | tr '\n' ' ')"; done; }
U="$(curl -fsSL -A 'Mozilla/5.0' https://www.ableton.com/en/trial/ | grep -oE 'https://[^"'"'"' ]*trial[^"'"'"' ]*64[^"'"'"' ]*\.zip' | head -1)"; echo "page gives: $U"
if [[ -z "$U" ]]; then for v in 12.4.5 12.4.4 12.4.3 12.4.2 12.4.1 12.4 12.3.8 12.3.7 12.3.6 12.3.5 12.3.2 12.3 12.2.7 12.2.6; do U="https://cdn-downloads.ableton.com/channels/$v/ableton_live_trial_${v}_64.zip"; curl -fsI "$U" > /dev/null && break; U=; done; fi
echo "using $U"; [[ -n "$U" ]] || { bad "no download"; exit 1; }
curl -fsSLo /tmp/l.zip "$U"; ls -l /tmp/l.zip; python3 -c "import zipfile;z=zipfile.ZipFile('/tmp/l.zip');print(z.namelist());z.extractall('$HOME/Downloads')"; rm /tmp/l.zip
S="$(ls ~/Downloads/*nstaller*.exe | head -1)"
python3 - "$S" "${ENGINE:-usual}" <<'X'
import json,runpy,sys
m=runpy.run_path("/usr/libexec/xora/windows-apps",run_name="x"); n=m["tidy"](m["product_name"](sys.argv[1])); print("names:",n,"| kit:",m["installer_kind"](sys.argv[1]))
b=json.load(open("/usr/share/xora/windows-recipes.json")); r={"id":"ableton-live","name":"Ableton Live","match":"Ableton","files":{"als":"Ableton Live set"}}
if sys.argv[2]!="usual": r["engine"]=sys.argv[2]
b["recipes"].append(r); json.dump(b,open("/tmp/recipes.json","w"))
X
export XORA_RECIPES=/tmp/recipes.json; $W install | tail -1
t=$SECONDS; timeout 1500 $W open "$S" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- & J=$!
for i in $(seq 145); do sleep 10; kill -0 $J 2>/dev/null || break; ls ~/.local/share/applications/xora-win-ableton* > /dev/null 2>&1 && break; done; say "icon after $((SECONDS-t)) s"
sleep 20; shot 1-installed; ps -eo pid,etimes,args | grep -iE '\.exe|[a-z]:\\' | grep -v grep | cut -c1-170
if kill -0 $J 2>/dev/null; then say "something the installer started is still open"; kill $J; sleep 10; fi
$W status | cut -c1-500; B="$(ls "$HERE/apps" | grep -i ableton | head -1)"; find "$HERE/apps/$B/drive_c" -iname 'Ableton Live*.exe' | head; du -sh "$HERE/apps/$B"
[[ -e "$HERE/apps/$B/app.json" ]] && ok "installs" || { bad install; tail -40 "$HERE/apps/$B/last-run.log"; exit 1; }


C="$HERE/apps/$B/drive_c"
pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out
E="$HERE/engine/wine-11.23"; P="$HERE/apps/$B"; [[ -d "$P/pfx" && ! -L "$P/pfx" ]] && P="$P/pfx"; X=(); [[ "$(uname -m)" == aarch64 ]] && X=(HODLL=libwow64fex.dll)
w() { env WINEPREFIX="$P" "${X[@]}" PATH="$E/bin:$PATH" WINEDEBUG=-all timeout "${T:-120}" "$E/bin/wine" "$@"; }
cpp() { # Microsoft's own C++ parts, all of them, in place of Wine's stand-ins
  curl -fsSLo /tmp/vc.exe https://aka.ms/vs/17/release/vc_redist.x64.exe; curl -fsSLo /tmp/vc86.exe https://aka.ms/vs/17/release/vc_redist.x86.exe
  rm -f "$C"/windows/{system32,syswow64}/{msvcp140,msvcp140_1,msvcp140_2,msvcp140_atomic_wait,msvcp140_codecvt_ids,vcruntime140,vcruntime140_1,concrt140,vccorlib140}.dll
  export WINEDLLOVERRIDES="$CPP"
  T=300 w /tmp/vc86.exe /repair /quiet /norestart; echo "x86 said $?"; T=300 w /tmp/vc.exe /repair /quiet /norestart; echo "x64 said $?"; unset WINEDLLOVERRIDES
  ls -l "$C"/windows/{system32,syswow64}/{msvcp140,vcruntime140,vcruntime140_1,concrt140}.dll | sed "s|$HERE||"
  for f in system32 syswow64; do strings -el "$C/windows/$f/msvcp140.dll" | grep -A1 -m1 FileVersion; done; }
CPP='winemenubuilder.exe=d;mshtml=d;msvcp140,msvcp140_1,msvcp140_2,msvcp140_atomic_wait,vcruntime140,vcruntime140_1,concrt140=n,b'
look() { # where is it stuck?
  local p; p="$(pgrep -f 'Program.Ableton Live' | xargs -r ps -o pid=,rss= -p | sort -k2 -n | tail -1 | awk '{print $1}')"
  echo "-- threads"; top -H -b -n 2 -d 5 -p "$p" | awk '/PID/{k++} k==2' | head -7
  w winedbg --command "info proc" | tee /tmp/procs | grep -i ableton
  local h; h="$(grep -i "Ableton Live" /tmp/procs | awk '{print $1}' | head -1)"
  T=200 w winedbg --command "attach 0x$h; bt all; detach" > "$OUT/stuck-$1.txt" 2>&1; ls -l "$OUT/stuck-$1.txt"; }
try() { # name song env...
  local n="$1" song="$2" t=$SECONDS w="" V; shift 2; pkill -f wineserver; sleep 4
  echo "=== $n: $(basename "${song:-no song}")"
  env "$@" $W run "$B" 0 ${song:+"$song"} > /dev/null 2>&1 & local j=$!
  for i in $(seq 22); do sleep 5; w="$(xdotool search --onlyvisible --name ' - Ableton Live 12 Trial' 2>/dev/null | head -1)"; [[ -n "$w" ]] && break; done
  if [[ -z "$w" ]]; then echo "stuck $n after $((SECONDS-t)) s"; shot "song-$n"; [[ -n "${LOOK:-}" ]] && look "$n"; else
    ok "$n: window after $((SECONDS-t)) s"; sleep 12; xdotool mousemove 661 687 click 1; sleep 25; shot "song-$n-in"; wins
    xdotool windowfocus "$w"; xdotool key space; sleep 6; timeout 10 parec -d out.monitor --format=s16le --rate=44100 --channels=2 > /tmp/a.raw; shot "song-$n-play"
    V=$(sox -t raw -r 44100 -e signed -b 16 -c 2 /tmp/a.raw -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'); echo "loudest $n $V"
    xdotool key space
    top -b -n 2 -d 5 | awk '/PID/{k++} k==2' | sed -n 2,4p
    xdotool windowsize "$w" 1300 760; sleep 4; shot "song-$n-resized"
  fi
  find "$C" -name Log.txt -path '*Preferences*' -exec tail -3 {} \; | cut -c1-200
  grep -vE 'plugin_rs|Dispatching|MESA|starting FEX' "$HERE/apps/$B/last-run.log" | cut -c1-160 | sort | uniq -c | sort -rn | head -8
  kill $j; sleep 6; pkill -f 'Ableton Live'; sleep 4
}
DR="$(find "$C" -name 'Drums Lesson.als' | head -1)"; SU="$(ls "$(find "$C" -type d -path '*Lessons/Demo Songs' | head -1)"/*Suite*.als | head -1)"
V=(WINE_D3D_CONFIG=renderer=vulkan); G=("${V[@]}" "WINEDLLOVERRIDES=$CPP")
if [[ "$(uname -m)" == aarch64 ]]; then
  maps() { p="$(pgrep -f 'Program.Ableton Live' | xargs -r ps -o pid=,rss= -p | sort -k2 -n | tail -1 | awk '{print $1}')"; cat "/proc/$p/maps" > /tmp/maps; grep -E 'Vm|Threads' "/proc/$p/status"; free -m; }
  look() { maps; }
  LOOK=1 try life "$DR" "${V[@]}" WINEDEBUG=+virtual,+seh,+thread,+threadname,+loaddll; L="$HERE/apps/$B/last-run.log"
  F="$(grep -aoE 'handle_syscall_fault  info\[1\]=[0-9a-f]+' "$L" | tail -1 | grep -oE '[0-9a-f]+$')"; N="$(grep -an 'handle_syscall_fault  info' "$L" | tail -1 | cut -d: -f1)"
  T1="$(sed -n "${N:-1}p" "$L" | cut -d: -f1)"; echo "fault at $F thread $T1 line $N"; ls -l "$L"
  H="$(echo "${F:8:5}")"; { echo "# host map"; python3 - "$F" <<'X'
import sys
f=int(sys.argv[1],16)
for l in open("/tmp/maps"):
    a,b=[int(x,16) for x in l.split()[0].split("-")]
    if a<f+0x300000 and b>f-0x300000: print(l.rstrip())
X
    echo "# the thread"; grep -an "^$T1:" "$L" | grep -v dump_view | cut -c1-220 | head -80
    echo "# its memory"; python3 - "$L" "$F" <<'X'
import re,sys
f=int(sys.argv[2],16)
for n,l in enumerate(open(sys.argv[1],errors="replace"),1):
    for m in re.finditer(r"0x([0-9a-f]+) - 0x([0-9a-f]+)",l):
        if int(m[1],16)<=f<=int(m[2],16) and int(m[2],16)-int(m[1],16)<1<<28: print(n,l[:200].rstrip()); break
    else:
        m=re.search(r"\b0*([0-9a-f]{6,16}) ([0-9a-f]{4,8})\b",l)
        if m and "Nt" in l and int(m[1],16)<=f<int(m[1],16)+int(m[2],16)+0x100000 and int(m[1],16)>f-0x1000000: print(n,l[:200].rstrip())
X
    echo "# just before"; sed -n "$((${N:-300}-250)),$((${N:-300}+40))p" "$L" | cut -c1-200; } > "$OUT/life.txt" 2>&1; head -c 900000 "$OUT/life.txt" > /tmp/l && mv /tmp/l "$OUT/life.txt"
  exit 0
fi
cpp
[[ "$(uname -m)" == aarch64 ]] && G+=(FEX_SMCCHECKS=full)
env "${G[@]}" $W run "$B" 0 > /dev/null 2>&1 & j=$!; sleep 40; xdotool mousemove 661 687 click 1; sleep 150; shot warm; kill $j; sleep 8   # first run: the library
try good "" "${G[@]}"
LOOK=1 try drums "$DR" "${G[@]}"
try suite "$SU" "${G[@]}"
exit 0
