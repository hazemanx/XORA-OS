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
  for i in $(seq ${TRY:-22}); do sleep 5; w="$(xdotool search --onlyvisible --name ' - Ableton Live 12 Trial' 2>/dev/null | head -1)"; [[ -n "$w" ]] && break; done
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
export TRY=14; look() { :; }
cpp
steps() { # what each thread did, in order, without addresses or times
  python3 - "$HERE/apps/$B/last-run.log" "$OUT/steps-$1" <<'X'
import re,sys
main=[];names=[];files=[]
for l in open(sys.argv[1],errors="replace"):
    m=re.match(r"([\d.]+):([0-9a-f]{4}):(\w+):(\w+):(\S+) ?(.*)",l)
    if not m: continue
    t,th,lvl,ch,fn,rest=m.groups()
    if ch=="loaddll" and "Loaded" in rest: files.append(f"{th} load "+re.sub(r'.*L"(.*)" at.*',r"\1",rest).replace("\\\\","\\").split("\\")[-1])
    elif ch=="threadname": names.append(f"{t} {th} {rest.strip()[:110]}"); files.append(f"{th} name "+re.sub(r"[0-9a-f]{4}","",rest.strip())[-50:])
    elif ch in("file","ntdll") and "NtCreateFile" in fn: files.append(f"{th} open "+rest[-150:].strip())
    elif ch=="process" or ch=="thread": files.append(f"{th} {fn} {rest.strip()[:120]}")
    elif ch=="seh" and "code=" in rest: files.append(f"{th} exception "+re.sub(r".*code=(\S+) .*\((\S+)\+.*",r"\1 \2",rest.strip())[:80])
    elif ch in("module","winsock","ntoskrnl","rpc","ole") and lvl in("err","fixme","warn"): files.append(f"{th} {lvl} {fn} {rest.strip()[:140]}")
open(sys.argv[2]+".txt","w").write("\n".join(files)); open(sys.argv[2]+"-names.txt","w").write("\n".join(names)); print(len(files),"steps"); import lzma; lzma.open(sys.argv[2]+".xz","wt").write("\n".join(files))
X
}
ls "$C/windows/Fonts" | head -80 | tr '\n' ' '; echo; fc-match Arial; fc-match "Arial:bold"
try fontlog "$DR" "${G[@]}" WINEDEBUG=+timestamp,+file,+font,+dwrite,+d2d,+dxgi,+d3d10,+sync,+loaddll,+gdi,+heap+err
L="$HERE/apps/$B/last-run.log"; ls -l "$L"
python3 - "$L" "$OUT/font-$(uname -m)" <<'X'
import sys,re,lzma
L=[l.rstrip() for l in open(sys.argv[1],errors="replace")]
hits=[i for i,l in enumerate(L) if "live.banks.mxe64" in l and "Loaded" in l]; i=hits[-1] if hits else max(0,len(L)-60000)
main=[l[:330] for l in L[i:i+400000] if re.match(r"[\d.]+:0024:",l)]
lzma.open(sys.argv[2]+".xz","wt").write("\n".join(main[:60000])); print(len(main),"main-thread lines after the last part; font files:")
for l in L:
    if ("NtCreateFile" in l or "NtOpenFile" in l) and re.search(r"\.(ttf|otf|ttc|fon)",l,re.I) and ":0024:" in l[:30]: print("  ",re.sub(r'.*name=L"([^"]*)".*',r"\1",l)[:200])
X
if [[ "$(uname -m)" == aarch64 ]]; then
  F="$C/windows/Fonts"; for x in "arial:Liberation Sans" "arialbd:Liberation Sans:bold" "ariali:Liberation Sans:italic" "tahoma:Liberation Sans" "tahomabd:Liberation Sans:bold" "verdana:Liberation Sans" "segoeui:Liberation Sans" "segoeuib:Liberation Sans:bold"; do n="${x%%:*}"; [[ -e "$F/$n.ttf" ]] && echo "have $n"; cp -n "$(fc-match -f '%{file}' "${x#*:}")" "$F/$n.ttf"; done
  try fonts "$DR" "${G[@]}"
  try nodwritebold "$DR" "${V[@]}" "WINEDLLOVERRIDES=$CPP;d2d1=d"
  try fastfp "$DR" "${G[@]}" FEX_X87REDUCEDPRECISION=1 FEX_DISKCACHE=0
fi
exit 0
