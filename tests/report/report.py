#!/usr/bin/python3
"""What changed since the last build that passed, and which part did it.

  report.py NAME NUMBERS.json PARTS.tsv HISTORY_DIR good|bad SHA RUN

NUMBERS.json is {"idle_memory_used_mb": 1267, ...}; leave out what wasn't
measured. Keeps HISTORY_DIR/NAME.json (good builds only, newest last) and writes
HISTORY_DIR/NAME.md. Never fails a build: the hard limits do that.
"""
import json, os, statistics, sys, time

# name, unit, how big a change has to be before it's more than test noise
ROWS = {"iso_mb": ("ISO size", "MB", 40), "download_mb": ("Update download, all of it", "MB", 40), 
        "disk_used_gb": ("Installed size", "GB", 0.15), "system_mb": ("Installed size", "MB", 60),
        "idle_memory_used_mb": ("Idle memory", "MB", 45), "idle_cpu_percent": ("Background CPU", "%", 0.3), "boot_seconds": ("Boot time", "s", 3),
        "running_services": ("Background services", "", 0.5), "idle_wakeups_per_second": ("Wake-ups a second", "", 40)}
MB = 1e6


def num(x, unit):
    return f"{x:,.2f}".rstrip("0").rstrip(".") + (unit if unit == "%" else " " + unit if unit else "")


def main(name, numbers, parts, where, state, sha, run):
    now = {k: float(v) for k, v in json.load(open(numbers)).items() if k in ROWS and v not in (None, "", 0, "0")}
    p = {}
    for line in open(parts):
        n, _, what = line.rstrip("\n").partition("\t")
        if what and n.isdigit():
            p[what] = p.get(what, 0) + int(n)
    os.makedirs(where, exist_ok=True)
    path = os.path.join(where, name + ".json")
    try:
        past = json.load(open(path))
    except (OSError, ValueError):
        past = []
    last = past[-1] if past else None
    out = [f"# {name.upper()} build {run}: {'passed' if state == 'good' else 'did not pass'}", "",
           f"{time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime())}, version `{sha[:7]}`, compared with build {last['run']} (`{last['sha'][:7]}`), the last one that passed." if last
           else "The first build in this report, so there's nothing to compare with yet.", ""]
    alarms = []
    out += ["| | Now | Last good | Change | Usual (middle of the last 5) |", "|---|---|---|---|---|"]
    for k, (label, unit, noise) in ROWS.items():
        if k not in now:
            continue
        old = last["numbers"].get(k) if last else None
        five = [b["numbers"][k] for b in past[-5:] if k in b["numbers"]]
        d = now[k] - old if old is not None else None
        mark = ""
        if d is not None and abs(d) >= noise:
            mark = " ⬆" if d > 0 else " ⬇"
            if d > 0:
                alarms.append(f"**{label} went up by {num(d, unit)}** since the last good build.")
        # Small steps that each look like noise: compare with ten builds ago too.
        early = [b["numbers"][k] for b in past[-10:-5] if k in b["numbers"]]
        if len(early) >= 3 and len(five) >= 3 and not mark:
            creep = statistics.median(five[-2:] + [now[k]]) - statistics.median(early)
            if creep >= noise:
                alarms.append(f"**{label} is creeping up:** {num(creep, unit)} more than about ten builds ago.")
        out.append(f"| {label} | {num(now[k], unit)} | {num(old, unit) if old is not None else ''} | "
                   f"{'' if d is None else 'same' if abs(d) < 0.005 else ('+' if d > 0 else '-') + num(abs(d), unit)}{mark} | {num(statistics.median(five), unit) if five else ''} |")
    out += ["", "Power use isn't measured: that needs a real computer. Changes without an arrow are normal wobble of the test computer."]
    if last and p and last.get("parts"):
        q = last["parts"]
        ch = sorted(((p.get(n, 0) - q.get(n, 0), n) for n in {*p, *q}), key=lambda t: -abs(t[0]))
        big = [(d, n) for d, n in ch if abs(d) >= MB][:15]
        total = sum(d for d, n in ch if not n.startswith("XORA: /usr/lib/firmware"))
        out += ["", "## Which parts changed", "", f"All parts together: {total / MB:+,.0f} MB before compression."]
        out += ["", "| Part | Change | |", "|---|---|---|"] + [f"| {n} | {d / MB:+,.1f} MB | {'new' if n not in q else 'gone' if n not in p else ''} |" for d, n in big] if big else ["", "Nothing changed by 1 MB or more."]
        for d, n in big:
            if d >= 50 * MB:
                alarms.append(f"**{n}** {'is new and' if n not in q else 'grew and'} adds {d / MB:,.0f} MB.")
    out[4:4] = ["## Look at this", ""] + [f"- {a}" for a in alarms] + [""] if alarms else (["Nothing unusual.", ""] if last else [])
    text = "\n".join(out) + "\n"
    open(os.path.join(where, name + ".md"), "w").write(text)
    if state == "good" and now:
        past.append({"run": run, "sha": sha, "when": int(time.time()), "numbers": now, "parts": p})
        for b in past[:-1]:
            b.pop("parts", None)            # only the newest needs its parts list
        json.dump(past[-60:], open(path, "w"))
    print(text)


if __name__ == "__main__":
    main(*sys.argv[1:8])
