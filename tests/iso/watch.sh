#!/bin/bash
# On the test computer while it installs: sends the installer's own notes out
# once it's done or has given up, before the computer switches off. $1: where to.
while sleep 1; do grep -q "will now terminate" /run/t/out || [[ -s /tmp/xora-drive.log ]] || continue
  sleep 4
  { echo XORADRIVE; cat /tmp/xora-drive.log; echo "== out"; tail -n 40 /run/t/out
    echo "== anaconda"; grep -vE "DEBUG|DBG" /tmp/anaconda.log | tail -n 60
    echo "== program"; tail -n 60 /tmp/program.log
    echo "== avc"; journalctl -b --no-pager | grep -i "avc.*denied" | tail -n 10; echo XORAEND; } > "$1" 2>&1
  break
done
