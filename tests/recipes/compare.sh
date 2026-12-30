#!/bin/bash
# The same Windows apps through one translator, several times over.
#   compare.sh old|new|trimmed        (run as a normal user, with a display)
WAY="$1"; W=/usr/libexec/xora/windows-apps; R=~/.local/share/xora/windows; N=6
say() { echo "RES $WAY | $*"; }
sudo mkdir -p /usr/libexec/xora /usr/share/xora; sudo cp system_files/usr/libexec/xora/windows-apps $W
python3 - "$WAY" <<'P' | sudo tee /usr/share/xora/windows-recipes.json > /dev/null
import json,sys; d=json.load(open("system_files/usr/share/xora/windows-recipes.json"))
if sys.argv[1]!="old": d["recipes"].append({"id":"everything","name":"Everything else","match":".","engine":"wine-11.23"})
print(json.dumps(d))
P
$W install | tail -1; cd ~/Downloads
curl -fsSLO https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.9.9/npp.8.9.9.Installer.x64.exe
curl -fsSLO https://github.com/notepad-plus-plus/notepad-plus-plus/releases/download/v8.9.9/npp.8.9.9.portable.zip
curl -fsSLO https://github.com/ip7z/7zip/releases/download/26.06/7z2606-x64.msi
curl -fsSLO https://github.com/ip7z/7zip/releases/download/26.06/7z2606-extra.7z; mkdir -p x p; 7z x -y -ox 7z2606-extra.7z > /dev/null; (cd p; unzip -qo ../npp.*.zip); cd - > /dev/null
if [[ $WAY != old ]]; then python3 - "$WAY" <<'P'
import importlib.machinery,importlib.util,subprocess,sys,os,shutil
l=importlib.machinery.SourceFileLoader("wa","/usr/libexec/xora/windows-apps"); m=importlib.util.module_from_spec(importlib.util.spec_from_loader("wa",l)); l.exec_module(m)
r=next(x for x in m.book()["recipes"] if x["id"]=="everything"); m.get_recipe_engine(r); e=m.recipe_engine(r)
if sys.argv[1]=="trimmed": subprocess.run(f"find '{e}' -type f \\( -name '*.dll' -o -name '*.exe' -o -name '*.drv' -o -name '*.sys' -o -name '*.so' -o -name '*.ocx' -o -name '*.cpl' \\) -exec llvm-strip --strip-debug {{}} +",shell=True)
shutil.rmtree(os.path.join(m.BOXES,"portable"),ignore_errors=True); m.prepare("portable",r)
P
fi
[[ $WAY == old ]] && say "size: $(du -sm $R/engine | cut -f1) MB" || say "size: $(du -sm $R/engine/wine-11.23 | cut -f1) MB"
t=$(date +%s.%N); el() { echo "$(date +%s.%N) $t" | awk '{printf "%.1f",$1-$2}'; }
$W open ~/Downloads/npp.8.9.9.Installer.x64.exe /S | grep -q '"ok": true' && say "ok installs Notepad++ in $(el) s" || say "FAIL install Notepad++"
t=$(date +%s.%N); $W open ~/Downloads/7z2606-x64.msi /qn | grep -q '"ok": true' && say "ok installs 7-Zip in $(el) s" || say "FAIL install 7-Zip"
good=0; times=""; mem=""
for i in $(seq $N); do printf 'start\n' > ~/Documents/n$i.txt; t=$(date +%s.%N); $W run notepad 0 ~/Documents/n$i.txt > /dev/null 2>&1 & J=$!
    for _ in $(seq 400); do X="$(xdotool search --onlyvisible --name "n$i.txt" 2>/dev/null | tail -1)"; [[ -n "$X" ]] && break; sleep 0.1; done; times+=" $(el)"; sleep 8
    xdotool windowactivate --sync "$X" 2>/dev/null; xdotool mousemove 500 300 click 1; sleep 1; xdotool key ctrl+End; xdotool type --delay 40 "round $i works"; sleep 1; xdotool key ctrl+s; sleep 2
    P=0; for p in $(pgrep -f '\.exe|wineserver|umu|pressure-vessel'); do P=$((P + $(awk '/^Pss:/{print $2}' /proc/$p/smaps_rollup 2>/dev/null || echo 0))); done; mem+=" $((P / 1024))"
    xdotool key alt+F4; sleep 9; grep -q "round $i works" ~/Documents/n$i.txt && ! pgrep -f 'notepad\+\+|wineserver' > /dev/null && good=$((good+1)); wait $J; done
say "Notepad++ typed, saved and closed cleanly: $good of $N"; say "Notepad++ seconds to open:$times"; say "Notepad++ memory with everything beside it, MB:$mem"
good=0; for i in 1 2 3; do $W open ~/Downloads/p/notepad++.exe > /dev/null 2>&1 & J=$!; for _ in $(seq 60); do xdotool search --onlyvisible --name 'Notepad\+\+' > /dev/null 2>&1 && break; sleep 1; done; sleep 4; xdotool search --onlyvisible --name 'Notepad\+\+' > /dev/null && good=$((good+1)); xdotool key alt+F4; wait $J; sleep 3; done; say "32-bit Notepad++ opens: $good of 3"
for x in x64/7za.exe 7za.exe; do for th in 1 4; do $W open ~/Downloads/x/$x b 2 -mmt$th -md22 > /dev/null 2>&1; say "7-Zip speed, $x, $th thread(s): $(tr -d '\r' < $R/apps/portable/last-run.log | awk '/^Tot:/{print $4" MIPS"}')"; done; done
say "used: $(cat $R/apps/{notepad,portable}/recipe 2>/dev/null | tr '\n' ' ')"
