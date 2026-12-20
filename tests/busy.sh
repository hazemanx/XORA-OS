#!/bin/bash
# Test machine only: what's busy during the idle measurement.
sleep 5
{
    top -b -n2 -d 10 -o %CPU | awk '/^top -/{n++} n==2' | head -16
    echo
    systemctl list-units --state=activating --no-pager
    systemctl list-timers --no-pager | head -12
} > /tmp/busy.txt 2>&1
