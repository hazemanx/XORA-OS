#!/bin/bash
# FL Studio on ARM: does anything stay behind after closing, and is a real song
# the same with the fast setting on and off?   arm-close.sh OUT
OUT="$1"; mkdir -p "$OUT"; W="python3 /usr/libexec/xora/windows-apps"; HERE=~/.local/share/xora/windows
say() { echo "$(date +%T) $*"; }
main() { xdotool search --onlyvisible --name 'FL Studio 2026' 2>/dev/null | head -1; }
look() { ps -eo pid,ppid,stat,etimes,args | grep -E '\.exe|wineserver|windows-apps|bin/wine' | grep -v grep | cut -c1-150; for l in $(find "$HERE/apps/fl-studio" -maxdepth 1 -name running -printf '%i '); do grep ":$l " /proc/locks; done; }
mkdir -p ~/Downloads ~/Music; pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out
$W install | tail -1; curl -fsSLo ~/Downloads/fl.exe https://support.image-line.com/redirect/flstudio_win_installer; timeout 1500 $W open ~/Downloads/fl.exe /S; sleep 40; say "after installing"; look
F="$(find "$HERE/apps/fl-studio/drive_c/Program Files/Image-Line" -name FL64.exe | head -1)"; D="$(find "$(dirname "$F")/Data/Demo projects" -name '*Harmless Galactic.flp' | head -1)"
# The big song, with the setting on (whole song) and off (as far as it gets), and what stays behind each time.
for n in fast1 fast2 exact1 exact2; do v=$([[ $n == fast* ]] && echo 1 || echo 0); cp "$D" ~/Music/s.flp; chmod u+w ~/Music/s.flp; rm -f ~/Music/s.wav
    FEX_X87REDUCEDPRECISION=$v $W run fl-studio 0 /R /Ewav "$HOME/Music/s.flp" > /dev/null 2>&1 & J=$!
    for m in $(seq 60); do sleep 10; kill -0 $J 2>/dev/null || break; (( $(stat -c %s ~/Music/s.wav 2>/dev/null || echo 0) > 2500000 )) && break; done
    cp ~/Music/s.wav /tmp/$n.wav; say "$n: $(stat -c %s /tmp/$n.wav) bytes after $((m*10)) s"; kill $J
    for _ in $(seq 15); do pgrep -f 'wineserver|\.exe' > /dev/null || break; sleep 2; done; pgrep -f 'wineserver|\.exe' > /dev/null && { say "FAIL left behind"; look; pkill -f FL64.exe; pkill -f wineserver; sleep 5; } || say "ok nothing left behind"
    tail -c +81 /tmp/$n.wav | head -c 2293200 > /tmp/$n.raw; done
R="-t raw -r 44100 -e signed -b 16 -c 2"
echo "band (Hz): loudness of 13 s in dB, fast1 fast2 exact1 exact2"
for b in 20-60 60-120 120-250 250-500 500-1000 1000-2000 2000-4000 4000-8000 8000-16000; do l="$b:"; for n in fast1 fast2 exact1 exact2; do l+=" $(sox $R /tmp/$n.raw -n sinc -n 4095 $b stats 2>&1 | awk '/RMS lev/{print $4}')"; done; echo "$l"; done
for p in "fast1 fast2" "exact1 exact2" "fast1 exact1" "fast2 exact2"; do set -- $p; echo "difference $1 and $2: $(sox -m -v 1 $R /tmp/$1.raw -v -1 $R /tmp/$2.raw -n stats 2>&1 | awk '/RMS lev/{print $4}') dB (the song: $(sox $R /tmp/$1.raw -n stats 2>&1 | awk '/RMS lev/{print $4}') dB)"; done
