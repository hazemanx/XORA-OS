#!/bin/bash
# FL Studio's free trial through Windows Apps, used for real: install, open,
# play, save, export, restart. The trial can't reopen saved songs, so that part
# needs a licensed copy.   fl-try.sh OUT
set -uo pipefail
OUT="$1"; mkdir -p "$OUT" ~/Downloads ~/Music ~/Documents
W=/usr/libexec/xora/windows-apps; HERE=~/.local/share/xora/windows
say() { echo "$(date +%T) $*"; }
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null; }
wins() { for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do echo "   $(xdotool getwindowname "$w") | $(xdotool getwindowgeometry --shell "$w" | tr '\n' ' ')"; done; }
listen() { timeout "$1" parec -d out.monitor --format=s16le --rate=44100 --channels=2 > "/tmp/$2.raw"
  sox -t raw -r 44100 -e signed -b 16 -c 2 "/tmp/$2.raw" "/tmp/$2.wav"; sox "/tmp/$2.wav" -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'; }
loud() { awk -v l="${1:-0}" 'BEGIN{exit !(l>0.02)}'; }
main() { xdotool search --onlyvisible --name 'FL Studio 2026' 2>/dev/null | head -1; }
popups() { for _ in 1 2 3 4 5 6; do P="$(xdotool search --onlyvisible --name 'Problems loading|Welcome to FL|Song info|^Buy FL|^Warning|^Information|^Confirm' 2>/dev/null | tail -1)"; [[ -z "$P" ]] && return; say "closing: $(xdotool getwindowname "$P")"; xdotool windowfocus "$P"; sleep 1; xdotool key --clearmodifiers Escape; sleep 2; done; }
stop() { pkill -f 'FL64.exe'; sleep 6; pkill -f msedgewebview2; sleep 3; }
if [[ -z "${XORA:-}" ]]; then sudo mkdir -p /usr/libexec/xora /usr/share/xora; sudo cp system_files/usr/libexec/xora/windows-apps /usr/libexec/xora/; sudo cp system_files/usr/share/xora/windows-recipes.json /usr/share/xora/; fi
pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out; pactl info | grep -E 'Server Name|Default Sink'

$W install; S=~/Downloads/$(basename "$(curl -fsSLo /tmp/fl.exe -w '%{url_effective}' https://support.image-line.com/redirect/flstudio_win_installer)"); mv /tmp/fl.exe "$S"; ls -l "$S"
t=$SECONDS; timeout 1500 $W open "$S" /S; say "installed in $((SECONDS-t)) s"
L=~/.local/share/applications/xora-win-fl-studio-0.desktop; cat "$L"; $W status | cut -c1-600; du -sh "$HERE"/engine/* "$HERE"/apps/*
grep -q 'Name=FL Studio' "$L" 2>/dev/null && ok "installs and gets its icon" || { bad "install"; tail -30 "$HERE"/apps/fl-studio/last-run.log; exit 1; }
cp "$HERE/icons/fl-studio-0.png" "$OUT/icon.png"
D="$HERE/apps/fl-studio/drive_c"; I="$D/Program Files/Image-Line/FL Studio 2026"; ls -l "$D/windows/Fonts"; ls -ld "$D"/users/*/Documents
$W run fl-studio 0 > /dev/null 2>&1 &
t=$SECONDS; for _ in $(seq 120); do [[ -n "$(main)" ]] && break; sleep 1; done; say "window after $((SECONDS-t)) s"
sleep 45; shot 1-open; wins; [[ -n "$(main)" ]] && ok "opens" || bad "no FL Studio window"
xdotool mousemove 895 471 click 1; sleep 4; popups; sleep 2; shot 2-ready
ps -eo rss,args --sort=-rss | grep -iE 'FL64|wineserver|msedge' | grep -v grep | awk '{s+=$1} END{print "note  memory, all of FL Studio: " int(s/1024) " MB"}'
stop
find "$I/Data/Demo projects" -name '*.flp' -printf '%s %P\n' | sort -n | head -40
DEMO="$I/Data/Demo projects/Product demos/nucleon - Harmless Galactic.flp"
$W run fl-studio 0 "$DEMO" > /dev/null 2>&1 & sleep 70; popups; sleep 2; shot 3-song; wins
xdotool windowfocus "$(main)"; sleep 1; xdotool key space; sleep 4; shot 4-playing; V=$(listen 15 play); shot 4-playing-b; say "loudest: $V"
loud "$V" && ok "plays a song" || bad "no sound"
cp /tmp/play.wav "$OUT/heard.wav"; rm "$OUT/heard.wav"; sox /tmp/play.wav -n spectrogram -o "$OUT/heard.png" -x 700
pactl list sink-inputs | grep -E 'application.name|Latency|Sample Spec'
xdotool key space; sleep 1; xdotool key --clearmodifiers ctrl+shift+s; sleep 5; xdotool key --clearmodifiers ctrl+a; xdotool type --delay 60 'Z:'"$(echo ~/Music/xora-song.flp | tr / '\\')"; sleep 1; shot 5-save; xdotool key Return; sleep 8; shot 5-saved; popups
ls -l ~/Music; [[ "$(head -c4 ~/Music/xora-song.flp 2>/dev/null)" == FLhd ]] && ok "saves into the real Music folder" || bad "save"
K="$(XDG_CURRENT_DESKTOP=KDE KDE_SESSION_VERSION=6 xdg-mime query filetype ~/Music/xora-song.flp)"; [[ "$K" == application/x-xora-fl-studio-flp && "$(xdg-mime query default "$K")" == xora-win-fl-studio-0.desktop ]] && ok "a double-click on a song opens FL Studio" || bad "song files: $K"
stop
R="$I/Data/System/Render tests/BooBass.flp"; [[ -f "$R" ]] || R="$(find "$I/Data/System/Render tests" -iname 'boobass*.flp' | head -1)"; cp "$R" ~/Music/bass.flp
t=$SECONDS; ( timeout 240 $W run fl-studio 0 /R /Ewav ~/Music/bass.flp > /dev/null 2>&1 ) & J=$!; sleep 30; shot 6-export; wait $J
say "export took $((SECONDS-t)) s"; ls -l ~/Music; soxi ~/Music/bass.wav; E=$(sox ~/Music/bass.wav -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'); say "loudest in the export: $E"
loud "$E" && ok "exports a song to WAV" || bad "export"
if [[ "$(uname -m)" == aarch64 ]]; then   # does the fast setting change the sound? The same song with it off
    cp ~/Music/bass.wav /tmp/fast.wav; rm ~/Music/bass.wav
    FEX_X87REDUCEDPRECISION=0 timeout 400 $W run fl-studio 0 /R /Ewav "$HOME/Music/bass.flp" > /dev/null 2>&1; cp ~/Music/bass.wav /tmp/exact.wav
    soxi /tmp/fast.wav /tmp/exact.wav | grep -E 'Input|Duration|Precision'; cmp /tmp/fast.wav /tmp/exact.wav && say "identical"
    sox -m -v 1 /tmp/fast.wav -v -1 /tmp/exact.wav -n stats 2>&1 | grep -E 'Pk lev|RMS lev'; sox /tmp/exact.wav -n stats 2>&1 | grep -E 'Pk lev|RMS lev'
fi
for i in 1; do timeout 1900 python3 /usr/libexec/xora/speed song; python3 /usr/libexec/xora/speed status | grep -oE '[^{]*exporting a song[^}]*'; done > /tmp/song.txt 2>&1; cat /tmp/song.txt
grep -q 'seconds' /tmp/song.txt && [[ ! -e ~/.local/share/xora/speed/song ]] && ok "Speed Test times a real song export" || bad "Speed Test song"
$W run fl-studio 0 > /dev/null 2>&1 & J=$!; sleep 60; xdotool mousemove 895 471 click 1; sleep 3; popups; xdotool windowfocus "$(main)"; sleep 1; xdotool key --clearmodifiers alt+F4; sleep 5; shot 7-closing; for _ in $(seq 6); do pgrep -f FL64.exe > /dev/null || break; xdotool key --clearmodifiers n; sleep 3; done
sleep 25; ps -eo pid,etimes,args | grep -iE 'wine|\.exe' | grep -v grep | cut -c1-160; pgrep -f 'wineserver|FL64|\.exe' > /dev/null && { bad "something still runs after closing"; ps -eo pid,ppid,stat,etimes,args | grep -E "windows-apps|bin/wine|xora/speed" | grep -v grep | cut -c1-170; grep ":$(stat -c %i "$HERE/apps/fl-studio/running") " /proc/locks; } || ok "nothing runs after closing"
grep -ohE 'err:.*' "$HERE"/apps/fl-studio/last-run.log | sort | uniq -c | sort -rn | head
$W remove fl-studio; [[ ! -e "$HERE/apps/fl-studio" && -f ~/Music/xora-song.flp ]] && { [[ "$(uname -m)" == aarch64 ]] || [[ ! -e "$HERE/engine/wine-11.23" ]]; } && ok "removing it leaves the songs" || bad "remove"
exit $BAD
