#!/bin/bash
# Which translator settings make FL Studio faster on ARM? Each one exports the
# same demo song for the same time; more song written is faster.  arm-speed.sh OUT
OUT="$1"; mkdir -p "$OUT"; W="python3 /usr/libexec/xora/windows-apps"; HERE=~/.local/share/xora/windows; N=150
export WINEDEBUG=-all
nproc; grep -m1 Features /proc/cpuinfo
mkdir -p ~/Downloads ~/Music; $W install | tail -1; curl -fsSLo ~/Downloads/flstudio_win64_26.2.3.5893.exe https://support.image-line.com/redirect/flstudio_win_installer || exit 1
timeout 1500 $W open ~/Downloads/flstudio_win64_26.2.3.5893.exe /S
E="$HERE/engine/wine-11.23"; export WINEPREFIX="$HERE/apps/fl-studio" PATH="$E/bin:$PATH" HODLL=libwow64fex.dll WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=d;mshtml=d'
F="$(find "$WINEPREFIX/drive_c/Program Files/Image-Line" -name FL64.exe | head -1)"; D="$(find "$(dirname "$F")/Data/Demo projects" -name '*Harmless Galactic.flp' | head -1)"; ls -l "$F" "$D"
strings -el "$E/lib/wine/aarch64-windows/libarm64ecfex.dll" | grep -iE 'TSO|MULTIBLOCK|X87|FEX_' | head -40; strings "$E/lib/wine/aarch64-windows/libarm64ecfex.dll" | grep -E '^(FEX_)?[A-Z0-9_]*(TSO|MULTIBLOCK|X87|MAXINST|HOSTFEATURES|SMC)[A-Z0-9_]*$|^[A-Za-z0-9]*(TSO|Multiblock|X87|MaxInst|HostFeatures|SMC)[A-Za-z0-9]*$' | sort -u | head -40
try() { local n="$1"; shift; rm -rf ~/Music/t; mkdir -p ~/Music/t; cp "$D" ~/Music/t/s.flp; chmod u+w ~/Music/t/s.flp
    ( cd "$(dirname "$F")"; exec env "$@" timeout -s KILL $N wine FL64.exe /R /Ewav "Z:$(echo ~/Music/t/s.flp | tr / '\\')" ) > "$OUT/$n.log" 2>&1 & local J=$! line=""
    for i in $(seq $((N / 30))); do sleep 30; line+=" $(( $(stat -c %s ~/Music/t/s.wav 2>/dev/null || echo 0) / 1000 ))"; done
    top -b -n1 | grep -i fl64 | head -1; wait $J; wineserver -k; sleep 4
    echo "TRY $n [$*] kB at each 30 s:$line"; python3 - "$n" "$OUT" <<'P'
import sys,os,struct,array,math
p=os.path.expanduser("~/Music/t/s.wav")
b=open(p,"rb").read() if os.path.exists(p) else b""
i=b.find(b"data")
if i>0:
    ch,rate,_,_,bits=struct.unpack("<HIIHH",b[22:36]); fmt=struct.unpack("<H",b[20:22])[0]; raw=b[i+8:]; secs=len(raw)/(ch*bits/8*rate)
    import subprocess; open(f"{sys.argv[2]}/{sys.argv[1]}.raw","wb").write(raw[:int(rate*ch*bits/8)*8])
    print(f"    {secs:.1f} s of song, {ch} ch {rate} Hz {bits} bit fmt {fmt}")
P
}
try base A=1
try tso-off FEX_TSOENABLED=0
try tso-light FEX_VECTORTSOENABLED=0 FEX_MEMCPYSETTSOENABLED=0 FEX_HALFBARRIERTSOENABLED=0
try multiblock FEX_MULTIBLOCK=1 FEX_MAXINST=5000
try x87 FEX_X87REDUCEDPRECISION=1
try noavx FEX_HOSTFEATURES=disableavx
try all FEX_TSOENABLED=0 FEX_MULTIBLOCK=1 FEX_MAXINST=5000 FEX_X87REDUCEDPRECISION=1 FEX_SMCCHECKS=mtrack
try base2 A=1
for f in "$OUT"/*.raw; do echo "$(basename "$f") $(stat -c %s "$f") $(sha256sum < "$f" | cut -c1-12) $(sox -t raw -r 44100 -e signed -b 16 -c 2 "$f" -n stat 2>&1 | grep -E 'RMS.*amp' | tr -s ' ')"; done; rm -f "$OUT"/*.raw
