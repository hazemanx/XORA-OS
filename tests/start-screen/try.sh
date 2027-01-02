#!/bin/bash
# The start-up screen on a pretend display: no restart needed. Pictures in $1.
O="$1"; mkdir -p "$O"; cp -r system_files/usr/share/plymouth/themes/xora /usr/share/plymouth/themes/; mkdir -p /etc/plymouth
printf '[Daemon]\nTheme=xora\nShowDelay=0\n' > /etc/plymouth/plymouthd.conf
go() { Xvfb :7 -screen 0 "$1x24" > /dev/null 2>&1 & X=$!; sleep 2; DISPLAY=:7 plymouthd --no-daemon --debug --debug-file="$O/log-$1.txt" --mode=boot --tty="$(tty 2>/dev/null || echo /dev/tty0)" --kernel-command-line="splash plymouth.ignore-serial-consoles plymouth.ignore-udev" > "$O/out-$1.txt" 2>&1 & D=$!; sleep 3; plymouth show-splash; sleep 2; }
pic() { DISPLAY=:7 import -window root "$O/$1.png"; }
k() { DISPLAY=:7 xdotool "$@"; sleep 1; }
go 1920x1080; pic 1-starting
(while :; do plymouth ask-for-password --command="false" --number-of-tries=5; break; done) & sleep 2; pic 2-asks
k mousemove 900 500 click 1; k type hello; pic 3-typing; k key Return; sleep 1; pic 4-again
for _ in 1 2; do k type nope; k key Return; done; sleep 1; pic 5-forgot; k key Caps_Lock; pic 6-caps
plymouth quit; sleep 1; kill $D $X 2> /dev/null; sleep 1; go 1366x768; (plymouth ask-for-password > /dev/null) & sleep 2; pic 7-small; plymouth quit
grep -hiE "script.*(error|unexpect|expect)|parse error|renderer|x11|Could not|splash plugin" "$O"/log-1920*.txt | cut -c14- | sort | uniq -c | head -30
