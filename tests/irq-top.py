#!/usr/bin/env python3
"""Top wake-up sources between two /proc/interrupts snapshots, per second."""
import sys


def read(path):
    out = {}
    for line in open(path).read().splitlines()[1:]:
        f = line.split()
        nums = []
        for x in f[1:]:
            if not x.isdigit():
                break
            nums.append(int(x))
        out[f[0] + " " + " ".join(f[1 + len(nums):])] = sum(nums)
    return out


a, b, secs = read(sys.argv[1]), read(sys.argv[2]), float(sys.argv[3])
rows = sorted(((k, (v - a.get(k, 0)) / secs) for k, v in b.items()), key=lambda r: -r[1])
for name, rate in rows[:10]:
    print(f"{rate:8.1f}/s  {name}")
