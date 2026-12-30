#!/bin/bash
# Ableton Live stops at "Starting Max": what is it doing, and what changes that?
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

C="$HERE/apps/$B/drive_c"; L="$(find "$C" -name Log.txt -path '*Preferences*' | head -1)"; MAX="$(find "$C" -maxdepth 6 -type d -path '*Resources/Max' | head -1)"; echo "max: $MAX"
try() { # name env...
  local n="$1" t=$SECONDS p w=""; shift; pkill -f wineserver; sleep 4
  env "$@" $W run "$B" 0 > /dev/null 2>&1 & local j=$!
  for i in $(seq 36); do sleep 5; w="$(xdotool search --onlyvisible --name 'Untitled|Live 12 Trial' 2>/dev/null | head -1)"; [[ -n "$w" ]] && break; done
  if [[ -n "$w" ]]; then ok "$n: window after $((SECONDS-t)) s"; else echo "stuck $n after $((SECONDS-t)) s"; fi
  sleep 5; shot "why-$n"; wins
  p="$(pgrep -f 'Program/Ableton Live|Program.Ableton Live' | xargs -r ps -o pid=,rss= -p | sort -k2 -n | tail -1 | awk '{print $1}')"
  echo "-- busiest threads"; top -H -b -n 2 -d 5 -p "${p:-1}" | awk '/PID/{k++} k==2' | head -8
  echo "-- waiting in"; for q in /proc/"${p:-1}"/task/*; do cat "$q/wchan" 2>/dev/null; echo; done | sort | uniq -c | sort -rn | head -5
  echo "-- children"; ps -eo pid,etimes,pcpu,args | grep -iE '\.exe' | grep -viE 'grep|system32' | cut -c1-160
  echo "-- app log"; find "$C" -name Log.txt -path '*Preferences*' -exec tail -4 {} \; | cut -c1-200
  echo "-- translator log"; sort "$HERE/apps/$B/last-run.log" | cut -c1-170 | sed 's/^[0-9a-f]*:\([0-9a-f]*:\)*//' | uniq -c | sort -rn | head -25
  find "$C" -iname '*.dmp' -newer "$HERE/apps/$B/app.json" | head -3
  kill $j; sleep 6; pkill -f 'Ableton Live'; sleep 4
}
try plain X=1
try logged WINEDEBUG=err+all,fixme+all,warn+module
try noweb WINEDLLOVERRIDES='winemenubuilder.exe=d;mshtml=d;libcef=d'
[[ "$(uname -m)" == aarch64 ]] && try reduced FEX_X87REDUCEDPRECISION=1
[[ "$(uname -m)" == aarch64 ]] && try strict FEX_MULTIBLOCK=0 FEX_VECTORTSOENABLED=1 FEX_MEMCPYSETTSOENABLED=1 FEX_HALFBARRIERTSOENABLED=1
mv "$MAX" "$MAX.away"; try nomax X=1; mv "$MAX.away" "$MAX"
exit 0
