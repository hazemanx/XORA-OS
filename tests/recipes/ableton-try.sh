#!/bin/bash
# Ableton Live's trial: how far it gets before it asks for an Ableton account.
#   ableton-try.sh OUT      (ENGINE=usual or a recipe engine)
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
t=$SECONDS; timeout 1200 $W open "$S" /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- & J=$!; for i in $(seq 78); do sleep 15; kill -0 $J 2>/dev/null || break; (( i % 12 == 4 )) && { shot "1-install-$i"; wins; }; done; wait $J; say "installer done in $((SECONDS-t)) s"
$W status | cut -c1-500; B="$(ls "$HERE/apps" | grep -i ableton | head -1)"; find "$HERE/apps/$B/drive_c" -iname 'Ableton Live*.exe' | head; du -sh "$HERE/apps/$B"
[[ -e "$HERE/apps/$B/app.json" ]] && ok "installs" || { bad install; tail -40 "$HERE/apps/$B/last-run.log"; exit 1; }
t=$SECONDS; $W run "$B" 0 > /dev/null 2>&1 & for i in 20 40 60 90 120; do while (( SECONDS - t < i )); do sleep 1; done; shot "2-open-$i"; say "at $i s"; wins; done
xdotool search --onlyvisible --name 'Ableton|Live|Untitled' > /dev/null && ok "opens" || bad "no window"
ps -eo rss,args --sort=-rss | grep -i 'live' | grep -v grep | head -3 | cut -c1-120
tail -5 "$HERE/apps/$B/last-run.log"; find "$HERE/apps/$B/drive_c" -name Log.txt -path '*Preferences*' -exec tail -25 {} \;
exit $BAD
