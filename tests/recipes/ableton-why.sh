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
try() { # name song env...
  local n="$1" song="$2" t=$SECONDS w="" V; shift 2; pkill -f wineserver; sleep 4
  echo "=== $n: $(basename "${song:-no song}")"
  env "$@" $W run "$B" 0 ${song:+"$song"} > /dev/null 2>&1 & local j=$!
  for i in $(seq 30); do sleep 5; w="$(xdotool search --onlyvisible --name ' - Ableton Live 12 Trial' 2>/dev/null | head -1)"; [[ -n "$w" ]] && break; done
  if [[ -z "$w" ]]; then echo "stuck $n after $((SECONDS-t)) s"; shot "song-$n"; else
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
D="$(find "$C" -type d -path '*Lessons/Demo Songs' | head -1)"; ls "$D"
try empty "" X=1
try drums "$(find "$C" -name 'Drums Lesson.als' | head -1)" X=1
for k in Lite Intro Standard Suite; do S="$(ls "$D"/*"$k"*.als 2>/dev/null | head -1)"; [[ -n "$S" ]] && try "$k" "$S" X=1; done
try vulkan "" WINE_D3D_CONFIG=renderer=vulkan
exit 0
