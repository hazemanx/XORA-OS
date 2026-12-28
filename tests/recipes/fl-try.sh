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
  drive() { find "$P" -name FL64.exe 2>/dev/null | head -1 | sed "s|/drive_c/.*|/drive_c|"; }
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
python3 -c "import runpy;m=runpy.run_path('system_files/usr/libexec/xora/windows-apps',run_name='x');p='$HOME/Downloads/fl.exe';print('names:',m['version_text'](p),'| kit:',m['installer_kind'](p))"
t=$SECONDS; ( inst /S ) & I=$!
for i in $(seq 60); do sleep 15; kill -0 $I 2>/dev/null || break; (( i % 8 == 1 )) && { shot "1-install-$i"; wins; }; done
kill -0 $I 2>/dev/null && { bad "the installer didn't finish in 15 minutes"; shot 1-install-stuck; }
D="$(drive)"; EXE="$(find "$D" -name FL64.exe | head -1)"; say "installed in $((SECONDS-t)) s: $EXE"; du -sh "$D"
[[ -n "$EXE" ]] && ok "installs" || { bad "FL64.exe isn't there"; tail -40 "$OUT"/install.txt; exit 1; }
ls "$(dirname "$EXE")"; 
DEMO="$(find "$D" -name 'nucleon - Harmless Galactic.flp' | head -1)"
F="$D/windows/Fonts"; ls "$F" | head -40
if [[ "${FONTS:-1}" == 1 ]]; then
  cp -n "$(fc-match -f '%{file}' 'Liberation Sans:bold')" "$F/arialbd.ttf"; cp -n "$(fc-match -f '%{file}' 'Liberation Sans')" "$F/verdana.ttf"
  cp -n "$(fc-match -f '%{file}' 'Noto Sans CJK JP')" "$F/msgothic.ttc"; fi
start() { ( WINEDEBUG="$DBG" go "$EXE" "$@" > "$OUT/$N.txt" 2>&1; echo "left with $?" >> "$OUT/$N.txt" ) & }
stop() { pkill -f FL64.exe; sleep 6; pkill -f msedgewebview2; sleep 2; }
main() { xdotool search --name '^FL Studio' 2>/dev/null | head -1; }
clear_popups() { for _ in 1 2 3 4 5; do P1="$(xdotool search --onlyvisible --name 'Problems loading|Welcome to FL|^Warning|^Information|^Confirm' 2>/dev/null | tail -1)"; [[ -z "$P1" ]] && return; say "popup: $(xdotool getwindowname "$P1")"; xdotool windowfocus "$P1" key --clearmodifiers Escape; sleep 2; done; }
export DBG="err+all,warn+module"; N=first; start; sleep 75; shot 2-first; wins
[[ -n "$(main)" ]] && ok "opens" || bad "no FL Studio window"
xdotool mousemove 895 471 click 1; sleep 4; shot 2-first-b; clear_popups; stop
grep -iE 'image-line|plugins' "$OUT/first.txt" | grep -iE 'not found|fail' | cut -c1-240 | sort -u | head -20
export DBG=err+all; N=demo; start "$(echo "Z:$DEMO" | tr / '\\')"; sleep 75; shot 4-demo; wins; clear_popups; sleep 3; shot 4-demo-b
xdotool windowfocus "$(main)" key space; sleep 6; L=$(level 12); shot 5-playing; say "loudest: $L"
awk -v l="${L:-0}" 'BEGIN{exit !(l>0.02)}' && ok "plays a song" || bad "no sound"
sox -t raw -r 44100 -e signed -b 16 -c 2 /tmp/a.raw "$OUT/heard.ogg"; sox "$OUT/heard.ogg" -n spectrogram -o "$OUT/heard.png" -x 700 2>/dev/null
top -b -n1 | head -14 | tail -8
xdotool key space; sleep 1; xdotool key --clearmodifiers ctrl+shift+s; sleep 6; shot 6-save; wins
xdotool type --delay 60 'C:\xora-song.flp'; sleep 1; shot 6-save-b; xdotool key Return; sleep 6; shot 6-saved; clear_popups
S="$(find "$D" -maxdepth 1 -name 'xora-song*' | head -1)"; ls -l "$S"; [[ "$(head -c4 "$S" 2>/dev/null)" == FLhd ]] && ok "saves a project" || bad "save"
stop
cp "$DEMO" "$D/song.flp"; t=$SECONDS; N=render; ( WINEDEBUG=err+all timeout 300 bash -c "$(declare -f go); go \"\$@\"" x "$EXE" /R /Ewav 'C:\song.flp' > "$OUT/render.txt" 2>&1 ) & R=$!
sleep 40; shot 7-render; wait $R; say "export took $((SECONDS-t)) s"; X="$(find "$D" -maxdepth 1 -name 'song*.wav' | head -1)"; soxi "$X"; [[ -s "$X" ]] && ok "exports a WAV" || bad "export"; stop
grep -hE 'err:' "$OUT"/*.txt | sed 's/^[0-9a-f]*://' | sort | uniq -c | sort -rn | head -30
exit $BAD
