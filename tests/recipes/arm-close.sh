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
for how in close kill close kill close; do
    $W run fl-studio 0 > /dev/null 2>&1 & J=$!; sleep 50
    if [[ $how == kill ]]; then pkill -f 'FL64.exe'; else
        xdotool windowfocus "$(xdotool search --onlyvisible --name 'Welcome to FL' | head -1)"; xdotool key Escape; sleep 2; xdotool windowfocus "$(main)"; xdotool key --clearmodifiers alt+F4; sleep 4; for _ in 1 2 3 4 5 6; do pgrep -f FL64.exe > /dev/null || break; xdotool key --clearmodifiers n; sleep 3; done; fi
    t=$SECONDS; for _ in $(seq 30); do pgrep -f 'wineserver|\.exe' > /dev/null || break; sleep 2; done
    if pgrep -f 'wineserver|\.exe' > /dev/null; then say "FAIL $how: still there after 60 s"; look; kill -0 $J && say "XORA's helper is still waiting"; pkill -f wineserver; sleep 3; else say "ok $how: all gone after $((SECONDS-t)) s"; fi
done
for v in 1 0; do cp "$D" ~/Music/s$v.flp; chmod u+w ~/Music/s$v.flp; FEX_X87REDUCEDPRECISION=$v timeout -s TERM $((v ? 200 : 900)) $W run fl-studio 0 /R /Ewav "$HOME/Music/s$v.flp" > /dev/null 2>&1; pkill -f FL64.exe; sleep 8; ls -l ~/Music/s$v.wav; done
python3 - <<'P'
import os,array,math,struct
def rd(v):
    b=open(os.path.expanduser(f"~/Music/s{v}.wav"),"rb").read(); i=b.find(b"data"); f=struct.unpack("<HHIIHH",b[20:36]); a=array.array({16:"h",32:"f"}[f[5]]); raw=b[i+8:]; a.frombytes(raw[:len(raw)//a.itemsize*a.itemsize]); return f,a
f,a=rd(1); g,b=rd(0); print(f,g,len(a),len(b)); n=min(len(a),len(b)); sec=f[1]*f[2]
for s in range(0,n//sec+1):
    x,y=a[s*sec:(s+1)*sec],b[s*sec:min((s+1)*sec,n)]; m=min(len(x),len(y))
    if not m: break
    e=math.sqrt(sum((x[i]-y[i])**2 for i in range(m))/m); r=math.sqrt(sum(v*v for v in y[:m])/m)
    print(f"second {s}: level {20*math.log10(r+1e-12):.1f} dB, difference {20*math.log10(e+1e-12):.1f} dB")
P
