# Day in the life: sourced by the workflow (needs vm, mon, shot, SHOTS).
# Uses the computer the way three people would on a normal day, with real
# apps, and writes what worked, how long things took and how much memory it
# all used to shots/day-in-life.txt. Pictures: shots/tour/d*.png.
DAY=shots/day-in-life.txt
: > "${DAY}"
say() { echo "$*" | tee -a "${DAY}"; }
tour() { printf '%s\n' "$@" > /tmp/day.txt; python3 .github/scripts/vmctl.py /tmp/day.txt "${SHOTS}/tour" > /dev/null 2>&1 || true; }
mem() { vm "free -m | awk '/^Mem:/{print \$3\" MB used of \"\$2}'"; }
closeall() { vm "for a in org.onlyoffice.desktopeditors com.visualstudio.code org.kde.kdenlive org.gimp.GIMP org.mozilla.thunderbird_esr; do flatpak kill \$a; done; pkill -i -f 'desktopeditors|kwrite|firefox|kdenlive|gimp|elisa|thunderbird|gwenview'; pkill -x dolphin" > /dev/null 2>&1 || true; sleep 4; }

say "== Day in the life =="
say "Memory at the start: $(mem)"
say "Network: $(vm "curl -sI -m 10 https://www.apple.com | head -1" 2>&1 || echo none)"

# --- Morning, everyone: news in the browser, Files beside it ----------------
say ""; say "== Morning: browser + Files side by side =="
vm "systemd-run --user --quiet xdg-open https://en.wikipedia.org/wiki/Apple_Inc." || true
sleep 30
tour 'shot d01-browser'
say "Browser: $(vm "pgrep -a firefox | head -1 | cut -c1-60" || echo 'not running')"
tour 'key meta_l z' 'wait 1.5' 'click 489 92' 'wait 2' 'shot d02-snap-left' 'key esc' 'wait 1'
vm "systemd-run --user --quiet dolphin --new-window \$HOME/Documents" || true
sleep 6
tour 'key meta_l z' 'wait 1.5' 'click 548 92' 'wait 2' 'key esc' 'wait 1' 'shot d03-browser-and-files'
say "Memory with browser + Files: $(mem)"
closeall

# --- Apple engineer / coder ---------------------------------------------
say ""; say "== Coder =="
say "Terminal app: $(vm 'grep -m1 "^Name=" /usr/share/applications/org.kde.konsole.desktop' || echo missing)"
say "Before Developer Tools: $(vm 'for t in git python3 gcc make node cargo; do command -v $t >/dev/null && printf "%s yes, " $t || printf "%s no, " $t; done')"
vm "systemd-run --user --quiet konsole --workdir \$HOME" || true
sleep 6
tour 'type gcc --version\n' 'wait 2' 'shot d04a-terminal-offers-tools' 'type n\n' 'wait 1'
T0=$(date +%s)
vm "xora-devtools install --yes" > /tmp/devtools.txt 2>&1 || true
say "Install Developer Tools: $(tail -1 /tmp/devtools.txt) ($(( $(date +%s) - T0 )) s)"
vm 'mkdir -p $HOME/Code && printf "#include <stdio.h>\nint main(void){ puts(\"C works\"); return 0; }\n" > $HOME/Code/hello.c' || true
say "Compile and run: $(vm 'cd $HOME/Code && gcc hello.c -o hello && ./hello; node -e "console.log(\"Node works\")"; python3 -c "print(\"Python works\")"; echo "fn main(){println!(\"Rust works\");}" > hi.rs && rustc -o hi hi.rs && ./hi; make --version | head -1' 2>&1 | tr '\n' '|')"
tour 'type clear\n' 'type cd ~/Code && gcc hello.c -o hello && ./hello && node -e "console.log(1+1)" && cargo --version\n' 'wait 6' 'shot d04b-terminal-coding'
vm "systemd-run --user --quiet kwrite \$HOME/Code/hello.py" || true
sleep 6
tour 'type name = "XORA"\nprint("Hello, " + name)\n' 'wait 0.5' 'key ctrl s' 'wait 1.5' 'shot d04-text-edit-code'
say "Saved and run: $(vm 'python3 $HOME/Code/hello.py' 2>&1)"
closeall
T0=$(date +%s)
vm "echo xora | sudo -S flatpak install -y --noninteractive flathub com.visualstudio.code" > /tmp/vscode.txt 2>&1 || true
say "Install VS Code from the store: $(tail -1 /tmp/vscode.txt) ($(( $(date +%s) - T0 )) s)"
vm "systemd-run --user --quiet flatpak run com.visualstudio.code \$HOME/Code" || true
sleep 25
tour 'shot d05-vscode'
say "Memory with VS Code: $(mem)"
closeall

# --- Office worker ----------------------------------------------------------
say ""; say "== Office =="
vm "systemd-run --user --quiet flatpak run org.onlyoffice.desktopeditors --new:word" || true
sleep 30
tour 'click 720 450' 'wait 1' 'type Weekly report\n\nSales were up this week. The new store opens Monday.' 'wait 1' 'shot d06-office-writing'
say "Memory with Office: $(mem)"
closeall
vm "systemd-run --user --quiet flatpak run org.mozilla.thunderbird_esr" || true
sleep 20
tour 'shot d07-mail'
closeall

# --- Content creator --------------------------------------------------------
say ""; say "== Creator =="
T0=$(date +%s)
vm "echo xora | sudo -S flatpak install -y --noninteractive flathub org.kde.kdenlive org.gimp.GIMP" > /tmp/creator.txt 2>&1 || true
say "Install Kdenlive (video) + GIMP (photo) from the store: $(tail -1 /tmp/creator.txt) ($(( $(date +%s) - T0 )) s)"
vm "systemd-run --user --quiet flatpak run org.kde.kdenlive" || true
sleep 30
tour 'shot d08-video-editor'
say "Memory with the video editor: $(mem)"
closeall
IMG=$(vm 'ls $HOME/Documents/QuickLook/a-photo.jpg 2>/dev/null || ls $HOME/Pictures/*.jpg 2>/dev/null | head -1')
vm "systemd-run --user --quiet flatpak run org.gimp.GIMP ${IMG}" || true
sleep 40
tour 'shot d09-photo-editor'
say "Memory with the photo editor: $(mem)"
closeall
SONG=$(vm 'find $HOME -name "*.mp3" -o -name "*.flac" 2>/dev/null | head -1')
say "Music file: ${SONG:-none}"
[[ -n "${SONG}" ]] && vm "systemd-run --user --quiet elisa \"${SONG}\"" || true
sleep 10
tour 'shot d10-music'
closeall

# --- Everything at once ------------------------------------------------------
say ""; say "== Busy afternoon: browser, Files, Office, VS Code, Music all open =="
vm "systemd-run --user --quiet xdg-open https://en.wikipedia.org/wiki/Linux" || true
vm "systemd-run --user --quiet dolphin --new-window \$HOME" || true
vm "systemd-run --user --quiet flatpak run org.onlyoffice.desktopeditors" || true
vm "systemd-run --user --quiet flatpak run com.visualstudio.code" || true
vm "systemd-run --user --quiet elisa" || true
sleep 40
say "Memory with five apps open: $(mem)"
say "Biggest programs (MB): $(vm "ps -eo rss,comm --sort=-rss | awk 'NR>1 && NR<=9 {printf \"%s %d, \", \$2, \$1/1024}'")"
vm "gdbus call --session --dest org.kde.kglobalaccel --object-path /component/kwin --method org.kde.kglobalaccel.Component.invokeShortcut Overview" > /dev/null 2>&1 || true
sleep 2
tour 'shot d11-all-windows' 'key esc' 'wait 1' 'hold meta_l' 'key tab' 'wait 1' 'shot d12-app-switcher' 'release meta_l' 'wait 1'
closeall
say "Memory after closing everything: $(mem)"
for f in shots/tour/d*.ppm; do convert "$f" "${f%.ppm}.png" && rm -f "$f"; done
cat "${DAY}"
