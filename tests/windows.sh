#!/bin/bash
# Windows Apps, with real programs on a real processor (Intel or ARM): install
# the engine, install Notepad++ and 7-Zip as a person would, start Notepad++
# from its icon, type, save, and read the file back.
set -uo pipefail
W=system_files/usr/libexec/xora/windows-apps; OUT="${1:-win}"; mkdir -p "${OUT}" "$HOME/Documents" "$HOME/Downloads"
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
shot() { xdotool mousemove 1279 799; import -window root "${OUT}/$1.png" 2>/dev/null; }
sudo mkdir -p /usr/libexec/xora /usr/share/xora; sudo cp "$W" /usr/libexec/xora/; sudo cp system_files/usr/share/xora/windows-recipes.json /usr/share/xora/
W=/usr/libexec/xora/windows-apps
echo "$(uname -m), page size $(getconf PAGESIZE), $(nproc) cores"
t=$SECONDS; $W install; $W status; echo "note  engine installed in $((SECONDS - t)) s"
$W status | grep -q '"installed": true' && ok "engine installs" || { bad "engine"; tail -40 ~/.local/share/xora/windows/apps/portable/last-run.log; exit 1; }
du -sh ~/.local/share/xora/windows/* ~/.local/share/xora/windows/engine/* ~/.local/share/xora/windows/engine/umu/* 2>/dev/null
if [[ "$(uname -m)" == aarch64 ]]; then   # one translator, and which .NET and web parts it wants
    ls ~/.local/share/xora/windows/engine; [[ "$(ls ~/.local/share/xora/windows/engine | grep -vc '^ready')" == 1 ]] && ok "one translator on ARM" || bad "more than one translator"
fi
V=8.9.9
cd ~/Downloads
curl -fsSLO "https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v${NPP:-$V}/npp.${NPP:-$V}.Installer.x64.exe"
curl -fsSLO "https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v${NPP:-$V}/npp.${NPP:-$V}.portable.zip"
curl -fsSLO "https://github.com/ip7z/7zip/releases/download/26.06/7z2606-x64.msi"
ls -l; cd - > /dev/null
t=$SECONDS; $W open ~/Downloads/npp.*.Installer.x64.exe /S; echo "note  Notepad++ installed in $((SECONDS - t)) s"
t=$SECONDS; $W open ~/Downloads/7z2606-x64.msi /qn; echo "note  7-Zip (msi) installed in $((SECONDS - t)) s"
$W status; for f in ~/.local/share/applications/xora-win-*; do echo "== $f"; cat "$f"; done; file ~/.local/share/xora/windows/icons/*; cp ~/.local/share/xora/windows/icons/*.png "${OUT}/"
ls ~/.local/share/applications/xora-win-notepad*.desktop > /dev/null 2>&1 && ok "Notepad++ gets an icon in the app grid" || bad "no Notepad++ icon"
ls ~/.local/share/applications/xora-win-7*.desktop > /dev/null 2>&1 && ok "7-Zip (.msi) gets an icon" || bad "no 7-Zip icon"
BOX="$(basename "$(ls -d ~/.local/share/xora/windows/apps/notepad* | head -1)")"
printf 'start\n' > ~/Documents/note.txt
t=$SECONDS; $W run "$BOX" 0 ~/Documents/note.txt & 
for _ in $(seq 90); do WIN="$(xdotool search --name 'Notepad\+\+' 2>/dev/null | tail -1)"; [[ -n "$WIN" ]] && break; sleep 1; done
echo "note  Notepad++ window after $((SECONDS - t)) s"; sleep 12; shot 1-notepadpp
xprop -id "$WIN" WM_CLASS _NET_WM_NAME
xdotool windowactivate --sync "$WIN" 2>/dev/null; xdotool mousemove 500 300 click 1; sleep 1
xdotool key ctrl+End; xdotool type --delay 60 "typed in a Windows app on $(uname -m)"; sleep 1; xdotool key ctrl+s; sleep 3; shot 2-typed
cat ~/Documents/note.txt
grep -q "typed in a Windows app on $(uname -m)" ~/Documents/note.txt && ok "types and saves into the real Documents folder" || bad "text didn't reach the file"
ps -eo rss,args --sort=-rss | grep -iE 'wine|notepad|\.exe|FEX' | grep -v grep | head -8 | cut -c1-140
free -m
xdotool key alt+F4; sleep 8
pgrep -af 'notepad\+\+|wineserver' && bad "something still runs after closing" || ok "nothing runs after the app is closed"
if [[ "$(uname -m)" == aarch64 ]]; then [[ -s ~/.local/share/xora/windows/apps/$BOX/saved-work.json ]] && ok "keeps its translation, sealed" || bad "no sealed translation"; fi
t=$SECONDS; $W run "$BOX" 0 & for _ in $(seq 60); do xdotool search --name 'Notepad\+\+' > /dev/null 2>&1 && break; sleep 0.5; done; echo "note  second start: window after $((SECONDS - t)) s"
sleep 5; xdotool key alt+F4; wait
# An app that needs no installing, 32-bit Intel.
mkdir -p ~/Downloads/p && (cd ~/Downloads/p && unzip -qo ../npp.*.portable.zip); file ~/Downloads/p/notepad++.exe
$W open ~/Downloads/p/notepad++.exe & for _ in $(seq 60); do xdotool search --name 'Notepad\+\+' > /dev/null 2>&1 && break; sleep 1; done
sleep 10; shot 3-portable-32bit; xdotool search --name 'Notepad\+\+' > /dev/null && ok "opens a 32-bit portable app" || bad "32-bit portable app"
xdotool key alt+F4; wait
# Apps made with Microsoft's .NET need parts of their own.
cat > /tmp/h.cs <<'C'
using System; using System.Windows.Forms;
class H { [STAThread] static void Main() { Application.Run(new Form { Text = "XORA dotnet " + (IntPtr.Size * 8), Width = 500, Height = 300 }); } }
C
for a in x64:64 x86:32; do mcs -target:winexe -platform:${a%:*} -r:System.Windows.Forms.dll -r:System.Drawing.dll -out:$HOME/Downloads/net-${a%:*}.exe /tmp/h.cs; $W open ~/Downloads/net-${a%:*}.exe & J=$!
    for _ in $(seq 60); do xdotool search --onlyvisible --name "XORA dotnet ${a#*:}" > /dev/null 2>&1 && break; sleep 1; done; xdotool search --onlyvisible --name "XORA dotnet ${a#*:}" > /dev/null && ok "opens a ${a#*:}-bit .NET app" || bad "${a#*:}-bit .NET app"
    xdotool key alt+F4; sleep 2; pkill -f "net-${a%:*}.exe"; wait $J; done
echo not-an-app > ~/Downloads/bad.exe; $W open ~/Downloads/bad.exe | grep -q "Not a Windows app" && ok "refuses a broken file" || bad "opened junk"
$W remove "$BOX"; [[ -f ~/Documents/note.txt && ! -e ~/.local/share/xora/windows/apps/$BOX ]] && ok "removing an app leaves documents alone" || bad "remove"
exit $BAD
