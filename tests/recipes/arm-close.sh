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
for v in 1 0; do cp "$D" ~/Music/s$v.flp; chmod u+w ~/Music/s$v.flp; t=$SECONDS
    FEX_X87REDUCEDPRECISION=$v $W run fl-studio 0 /R /Ewav "$HOME/Music/s$v.flp" > /dev/null 2>&1 & J=$!
    for m in $(seq $((v ? 28 : 24))); do sleep 30; kill -0 $J 2>/dev/null || break; (( m % 4 == 1 )) && { import -window root "$OUT/s$v-$m.png"; say "$v: $(stat -c %s ~/Music/s$v.wav 2>/dev/null) bytes"; }; done
    kill -0 $J 2>/dev/null && { say "$v: stopping it"; cp ~/Music/s$v.wav /tmp/s$v.wav; kill $J; } || { say "$v: done by itself after $((SECONDS-t)) s"; cp ~/Music/s$v.wav /tmp/s$v.wav; }
    for _ in $(seq 15); do pgrep -f 'wineserver|\.exe' > /dev/null || break; sleep 2; done; pgrep -f 'wineserver|\.exe' > /dev/null && { say "FAIL left behind"; look; pkill -f FL64.exe; pkill -f wineserver; sleep 5; } || say "ok nothing left behind"; ls -l /tmp/s$v.wav; done
python3 - <<'P'
import os,array,math,struct
def rd(v):
    b=open(f"/tmp/s{v}.wav","rb").read(); i=b.find(b"data"); f=struct.unpack("<HHIIHH",b[20:36]); a=array.array({16:"h",32:"f"}[f[5]]); raw=b[i+8:]; a.frombytes(raw[:len(raw)//a.itemsize*a.itemsize]); return f,a
f,a=rd(1); g,b=rd(0); print(f,g,len(a),len(b)); n=min(len(a),len(b)); sec=f[1]*f[2]
for s in range(0,n//sec+1):
    x,y=a[s*sec:(s+1)*sec],b[s*sec:min((s+1)*sec,n)]; m=min(len(x),len(y))
    if not m: break
    e=math.sqrt(sum((x[i]-y[i])**2 for i in range(m))/m); r=math.sqrt(sum(v*v for v in y[:m])/m)
    print(f"second {s}: level {20*math.log10(r+1e-12):.1f} dB, difference {20*math.log10(e+1e-12):.1f} dB")
P
