#!/bin/bash
# The ARM translator by itself, one small step at a time.   arm-look.sh OUT
OUT="$1"; mkdir -p "$OUT"; E=~/.local/share/xora/windows/engine/wine-11.23
export WINEPREFIX=~/look WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=d;mshtml=d' PATH="$E/bin:$PATH"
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
( WINEDEBUG=+err,+loaddll,+process step 5-fl 600 wine /tmp/fl.exe /S ) & J=$!
for i in $(seq 12); do sleep 45; kill -0 $J 2>/dev/null || break; import -window root "$OUT/5-fl-$i.png"; du -sm "$WINEPREFIX" | cut -f1; ps -eo pcpu,rss,etimes,args --sort=-pcpu | grep -iE '\.exe|wineserver' | grep -v grep | head -4 | cut -c1-130; done; wait $J
grep -E 'err:|starting|exit' "$OUT/5-fl.log" | sort | uniq -c | sort -rn | head -40 | cut -c1-220
ls "$WINEPREFIX/drive_c/Program Files/Image-Line" 2>/dev/null; wineserver -k; for f in "$OUT"/*.log; do tail -c 400000 "$f" > /tmp/x; mv /tmp/x "$f"; done
