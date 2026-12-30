#!/bin/bash
# The ARM translator by itself, one small step at a time.   arm-look.sh OUT
OUT="$1"; mkdir -p "$OUT"; E=~/.local/share/xora/windows/engine/wine-11.23
export HODLL=libwow64fex.dll WINEPREFIX=~/look WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=d;mshtml=d' PATH="$E/bin:$PATH"
say() { echo "$(date +%T) $*"; }
step() { local n="$1" t="$2"; shift 2; local s=$SECONDS; timeout -k 5 "$t" "$@" > "$OUT/$n.log" 2>&1; local r=$?; echo "$(date +%T) $n: exit $r in $((SECONDS-s)) s"; tail -n 12 "$OUT/$n.log" | cut -c1-220; import -window root "$OUT/$n.png" 2>/dev/null; }
getconf PAGESIZE; uname -r; ls -la "$E"/bin | head -30; ls "$E"/lib/wine; ls "$E"/lib/wine/aarch64-windows | grep -iE 'fex|wow64|box|xtajit'
step 1-boot 400 wine wineboot -i; ps -eo etimes,args | grep -iE 'wine|\.exe' | grep -v grep | cut -c1-120
step 2-arm-cmd 60 wine cmd /c ver
ls "$WINEPREFIX/drive_c/windows/system32" | grep -iE 'fex|xtajit'
curl -fsSL -o /tmp/7z.exe https://github.com/ip7z/7zip/releases/download/26.00/7z2600-x64.exe || curl -fsSL -o /tmp/7z.exe https://www.7-zip.org/a/7z2409-x64.exe; ls -l /tmp/7z.exe
WINEDEBUG=+loaddll,+err step 3-7zip 120 wine /tmp/7z.exe /S
find "$WINEPREFIX/drive_c" -name '7z.exe' | head -2; Z="$(find "$WINEPREFIX/drive_c" -name '7z.exe' | head -1)"; [[ -n "$Z" ]] && step 4-x64 120 wine "$Z" b -mmt1 1
curl -fsSLo /tmp/fl.exe https://support.image-line.com/redirect/flstudio_win_installer
( WINEDEBUG=+err step 5-fl 1200 wine /tmp/fl.exe /S ) & J=$!
for i in $(seq 40); do sleep 30; kill -0 $J 2>/dev/null || break; import -window root "$OUT/5-fl-$i.png"; du -sm "$WINEPREFIX" | cut -f1; ps -eo pcpu,rss,etimes,args --sort=-pcpu | grep -iE '\.exe|wineserver' | grep -v grep | head -3 | cut -c1-130
  V="$(ps -eo pid,etimes,args | awk '/VC_redist/ && !/awk/ && $2>150{print $1}')"; [[ -n "$V" ]] && { say "helper stuck for 150 s, closing it"; kill -9 $V; }; done; wait $J
grep -E 'err:|starting|exit' "$OUT/5-fl.log" | sort | uniq -c | sort -rn | head -40 | cut -c1-220
ls "$WINEPREFIX/drive_c/Program Files/Image-Line" 2>/dev/null; pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out
F="$WINEPREFIX/drive_c/Program Files/Image-Line/FL Studio 2026"; ls "$F" | head -40; for f in arialbd.ttf verdana.ttf; do cp -n /usr/share/fonts/liberation-sans*/LiberationSans-Bold.ttf "$WINEPREFIX/drive_c/windows/Fonts/$f" 2>/dev/null; done; fc-match -f '%{file}\n' 'Noto Sans CJK JP'; cp -n "$(fc-match -f '%{file}' 'Noto Sans CJK JP')" "$WINEPREFIX/drive_c/windows/Fonts/msgothic.ttc"
( cd "$F"; exec wine FL64.exe > "$OLDPWD/$OUT/6-open.log" 2>&1 ) & t=$SECONDS
for i in $(seq 12); do sleep 20; import -window root "$OUT/6-open-$i.png"; xdotool search --onlyvisible --name 'FL Studio' > /dev/null 2>&1 && say "a window after $((SECONDS-t)) s"; ps -eo pcpu,rss,etimes,args --sort=-pcpu | grep -iE 'FL64' | grep -v grep | head -1 | cut -c1-110; done
for w in $(xdotool search --onlyvisible --name .); do echo "   $(xdotool getwindowname "$w")"; done
wineserver -k; sleep 5; D="$(find "$F/Data/Demo projects" -name '*Harmless Galactic.flp' | head -1)"; ( cd "$F"; exec wine FL64.exe "$D" > "$OLDPWD/$OUT/7-song.log" 2>&1 ) &
sleep 150; xdotool key Escape; sleep 3; import -window root "$OUT/7-song.png"; xdotool windowfocus "$(xdotool search --onlyvisible --name 'FL Studio 2026' | head -1)"; xdotool key space; sleep 5; timeout 15 parec -d out.monitor --format=s16le --rate=44100 --channels=2 > /tmp/p.raw; import -window root "$OUT/7-playing.png"; sox -t raw -r 44100 -e signed -b 16 -c 2 /tmp/p.raw /tmp/p.wav; sox /tmp/p.wav -n stat 2>&1 | grep -E 'Maximum amp|RMS.*amp'; sox /tmp/p.wav "$OUT/heard.ogg"; sox /tmp/p.wav -n spectrogram -o "$OUT/heard.png" -x 700
ps -eo pcpu,rss,args --sort=-pcpu | grep FL64 | grep -v grep | head -2; pactl list sink-inputs | grep -E 'application.name|Latency'
wineserver -k; for f in "$OUT"/*.log; do tail -c 400000 "$f" > /tmp/x; mv /tmp/x "$f"; done
