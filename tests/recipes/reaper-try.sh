#!/bin/bash
# Reaper from the app store, used for real on Intel and ARM: open a song, play,
# save, export, open again.   reaper-try.sh OUT
set -uo pipefail
OUT="$1"; mkdir -p "$OUT" ~/Music; BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
shot() { import -window root "$OUT/$1.png" 2>/dev/null; }
wins() { for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do echo "   $(xdotool getwindowname "$w")"; done; }
loud() { awk -v l="${1:-0}" 'BEGIN{exit !(l>0.02)}'; }
R="flatpak run fm.reaper.Reaper"
pactl load-module module-null-sink sink_name=out > /dev/null; pactl set-default-sink out
t=$SECONDS; flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo; flatpak install --user -y --noninteractive flathub fm.reaper.Reaper > "$OUT/install.txt" 2>&1; echo "note  installed in $((SECONDS-t)) s"
flatpak info fm.reaper.Reaper | grep -E 'Version|Arch|Installed' && ok "installs" || { bad install; tail "$OUT/install.txt"; exit 1; }
sox -n -r 44100 -c 2 ~/Music/beat.wav synth 4 pluck C3 pluck E3 pluck G3 repeat 4 gain -6
cat > ~/Music/song.rpp <<X
<REAPER_PROJECT 0.1 "7.0"
  TEMPO 120 4 4
  SAMPLERATE 44100 1 0
  RENDER_FILE "$HOME/Music/export.wav"
  RENDER_FMT 0 2 44100
  <RENDER_CFG
    ZXZhdxgAAA==
  >
  <TRACK
    NAME Beat
    <ITEM
      POSITION 0
      LENGTH 20
      NAME beat
      <SOURCE WAVE
        FILE "$HOME/Music/beat.wav"
      >
    >
  >
>
X
flatpak info --show-permissions fm.reaper.Reaper | head -12; flatpak run --command=sh fm.reaper.Reaper -c 'ls -la $XDG_RUNTIME_DIR/pulse; echo $PULSE_SERVER; cat /etc/asound.conf /usr/share/alsa/alsa.conf.d/*pulse* 2>/dev/null | head -20; ls /usr/lib/*/libpulse*.so* /usr/lib/*/alsa-lib/ | head -20'
$R ~/Music/song.rpp > "$OUT/run.txt" 2>&1 & sleep 30; cat "$OUT/run.txt"; find ~/.var/app/fm.reaper.Reaper -iname 'reaper*.ini' | head; grep -iE 'audio|alsa|pulse|linux' ~/.var/app/fm.reaper.Reaper/config/REAPER/reaper.ini; shot 1-open; wins
sleep 6; for _ in 1 2 3 4 5 6; do N="$(xdotool search --onlyvisible --name 'About REAPER|Error opening|New Version|Warning' 2>/dev/null | tail -1)"; [[ -z "$N" ]] && break; xdotool windowactivate --sync "$N" key --clearmodifiers alt+F4; sleep 2; done
shot 2-ready; wins; M="$(xdotool search --onlyvisible --name 'REAPER v' | head -1)"; [[ -n "$M" ]] && ok "opens a song" || bad "no window"
xdotool windowactivate --sync "$M"; xdotool key space; sleep 1; pw-link -o; pw-link -i; pw-link REAPER:out1 out:playback_FL; pw-link REAPER:out2 out:playback_FR; pw-link -l; pactl get-default-sink; timeout 8 parec -d out.monitor --format=s16le --rate=44100 --channels=2 > /tmp/r.raw; shot 3-playing
V=$(sox -t raw -r 44100 -e signed -b 16 -c 2 /tmp/r.raw -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'); echo "note  loudest $V"; loud "$V" && ok "plays" || bad "no sound"
ps -eo rss,args --sort=-rss | grep -i reaper | grep -v grep | head -2 | cut -c1-90
xdotool key space; sleep 1; xdotool key ctrl+t; sleep 2; xdotool key Escape; B=$(md5sum < ~/Music/song.rpp); xdotool key ctrl+s; sleep 4; shot 4-saved; [[ "$B" != "$(md5sum < ~/Music/song.rpp)" ]] && ok "saves" || bad "save"
flatpak kill fm.reaper.Reaper; sleep 3
timeout 120 $R -renderproject ~/Music/song.rpp > "$OUT/render.txt" 2>&1; soxi ~/Music/export.wav; V=$(sox ~/Music/export.wav -n stat 2>&1 | awk '/Maximum amplitude/{print $3}'); loud "$V" && ok "exports to WAV" || bad "export"
flatpak kill fm.reaper.Reaper; $R ~/Music/song.rpp > /dev/null 2>&1 & sleep 20; shot 5-again; xdotool search --onlyvisible --name 'song' > /dev/null && ok "opens the saved song again" || bad "reopen"
flatpak kill fm.reaper.Reaper; exit $BAD
