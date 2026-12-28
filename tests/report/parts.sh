#!/bin/bash
# Every part of the system and how big it is: "bytes<TAB>name". Run inside it.
rpm -qa --qf '%{SIZE}\t%{NAME}\n' | awk -F'\t' '{s[$2]+=$1} END{for(n in s) printf "%d\t%s\n", s[n], n}'
for d in /usr/lib/xora/* /usr/libexec/xora /usr/share/xora /usr/share/plasma/plasmoids/org.xora.* /usr/share/wallpapers/*ora* /usr/lib/firmware/{amdgpu,qcom}; do
    [[ -e "$d" ]] && printf '%s\tXORA: %s\n' "$(du -sb "$d" 2> /dev/null | cut -f1)" "$d"; done
exit 0
