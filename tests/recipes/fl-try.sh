#!/bin/bash
# FL Studio's free trial, installed and used for real: open, play, export, save.
#   fl-try.sh ge|wine OUT
set -uo pipefail
ENGINE="$1"; OUT="$2"; mkdir -p "$OUT" ~/Downloads ~/Music ~/Documents
say() { echo "$(date +%T) $*"; }
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null; }
wins() { for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do echo "   $w $(xdotool getwindowname "$w") | $(xdotool getwindowgeometry --shell "$w" | tr '\n' ' ')"; done; }
level() { # seconds: loudest sound the computer plays in that time
  timeout "$1" parec -d out.monitor --format=s16le --rate=44100 --channels=2 > /tmp/a.raw
  sox -t raw -r 44100 -e signed -b 16 -c 2 /tmp/a.raw -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'; }
pulseaudio --start --exit-idle-time=-1; sleep 1
pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out

curl -fsSLo ~/Downloads/fl.exe -w 'from %{url_effective}\n' "https://support.image-line.com/redirect/flstudio_win_installer"
ls -l ~/Downloads/fl.exe; sha256sum ~/Downloads/fl.exe; file ~/Downloads/fl.exe
7z l ~/Downloads/fl.exe 2>/dev/null | head -30
strings -el ~/Downloads/fl.exe | grep -iE 'nullsoft|inno setup|FileDescription|ProductVersion' | head

if [[ $ENGINE == ge ]]; then
  sudo mkdir -p /usr/libexec/xora; sudo cp system_files/usr/libexec/xora/windows-apps /usr/libexec/xora/
  W=/usr/libexec/xora/windows-apps; $W install; export WINEDEBUG=-all,err+all
  inst() { $W open ~/Downloads/fl.exe "$@"; }
  P=$(python3 - <<'X'
import os;print(os.path.expanduser("~/.local/share/xora/windows/apps"))
X
)
  drive() { ls -d "$P"/fl*/pfx/drive_c 2>/dev/null | head -1; }
  go() { local b; b=$(basename "$(dirname "$(dirname "$(drive)")")"); python3 - "$b" "$@" <<'X'
import runpy,sys
m=runpy.run_path("/usr/libexec/xora/windows-apps",run_name="x"); sys.exit(m["wine"](sys.argv[1],sys.argv[2:]) or 0)
X
  }
else
  V=11.23; mkdir -p ~/w; curl -fsSL "https://github.com/Kron4ek/Wine-Builds/releases/download/$V/wine-$V-staging-amd64-wow64.tar.xz" -o /tmp/w.tar.xz; sha256sum /tmp/w.tar.xz; ls -l /tmp/w.tar.xz
  tar xJf /tmp/w.tar.xz -C ~/w --strip-components=1; export PATH="$HOME/w/bin:$PATH" WINEPREFIX=~/pfx WINEDEBUG=-all,err+all WINEDLLOVERRIDES="winemenubuilder.exe=d;mscoree=d;mshtml=d"
  wine --version; wineboot -i > "$OUT/boot.txt" 2>&1
  inst() { wine ~/Downloads/fl.exe "$@" > "$OUT/install.txt" 2>&1; }
  drive() { echo ~/pfx/drive_c; }
  go() { wine "$@"; }
fi
t=$SECONDS; ( inst /S ) & I=$!
for i in $(seq 60); do sleep 15; kill -0 $I 2>/dev/null || break; (( i % 8 == 1 )) && { shot "1-install-$i"; wins; }; done
kill -0 $I 2>/dev/null && { bad "the installer didn't finish in 15 minutes"; shot 1-install-stuck; }
D="$(drive)"; EXE="$(find "$D" -name FL64.exe | head -1)"; say "installed in $((SECONDS-t)) s: $EXE"; du -sh "$D"
[[ -n "$EXE" ]] && ok "installs" || { bad "FL64.exe isn't there"; tail -40 "$OUT"/install.txt; exit 1; }
ls "$(dirname "$EXE")"; find "$D" -iname '*.flp' | head -40
DEMO="$(find "$D" -iname '*.flp' -path '*emo*' -size +20k | head -1)"; say "demo: $DEMO"
t=$SECONDS; ( go "$EXE" > "$OUT/run.txt" 2>&1; echo "left with $?" >> "$OUT/run.txt" ) &
for i in $(seq 24); do sleep 10; (( i == 2 || i == 4 || i == 7 || i == 12 || i == 24 )) && { shot "2-open-$((i*10))s"; say "at $((i*10)) s"; wins; }; done
xdotool search --name 'FL Studio' > /dev/null && ok "opens" || bad "no FL Studio window"
xdotool key space; say "sound of an empty project: $(level 4)"; xdotool key space
ps -eo rss,args --sort=-rss | grep -iE 'FL64|wineserver|ilbridge' | grep -v grep | head -5 | cut -c1-120
xdotool key alt+F4; sleep 8; shot 3-closing; wins; pkill -f FL64.exe; sleep 5
if [[ -n "$DEMO" ]]; then
  ( go "$EXE" "$(echo "Z:$DEMO" | tr / '\\')" > "$OUT/demo.txt" 2>&1 ) & sleep 90; shot 4-demo; wins
  xdotool key space; sleep 5; L=$(level 10); shot 5-playing; say "loudest: $L"
  awk -v l="${L:-0}" 'BEGIN{exit !(l>0.02)}' && ok "plays a song" || bad "no sound"
  pkill -f FL64.exe; sleep 5
fi
grep -hE 'err:' "$OUT"/*.txt | sed 's/^[0-9a-f]*://' | sort | uniq -c | sort -rn | head -30
exit $BAD
