#!/usr/bin/env python3
"""Drive the test machine like a person: move the pointer, click, type, and
take a picture after each step. Reads a tour file (tests/tour.txt).

Tour lines (coordinates are screen pixels on the 1440x900 test screen):
  move X Y            point at X,Y
  click X Y [right]   click there (left unless 'right')
  dclick X Y          double-click
  down X Y / up X Y   press / release the left button (for dragging)
  key K [K...]        press keys together, e.g. 'key esc', 'key ctrl q'
  hold K / release K  keep a key down (e.g. hold meta_l ... release meta_l)
  type TEXT           type the rest of the line; \n presses Enter, \t Tab
  wait S              pause S seconds
  steady S            wait until the screen stops changing (S seconds at most)
  press S click X Y   do it, then wait until a new page is up; try again, at most
  press S key K       three times, S seconds each. For slow, emulated computers.
  shot NAME           save a picture as NAME.ppm
  # ...               comment
"""
import json, os, socket, sys, time

W, H = 1440, 900
sock = socket.socket(socket.AF_UNIX)
sock.connect("/tmp/qmp.sock")
f = sock.makefile("rw")

def qmp(cmd, **args):
    f.write(json.dumps({"execute": cmd, "arguments": args} if args else {"execute": cmd}) + "\n")
    f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            if "error" in r:
                print("QMP error:", r["error"], file=sys.stderr)
            return r

f.readline()  # greeting
qmp("qmp_capabilities")

def pos(x, y):
    qmp("input-send-event", events=[
        {"type": "abs", "data": {"axis": "x", "value": int(int(x) * 32767 / (W - 1))}},
        {"type": "abs", "data": {"axis": "y", "value": int(int(y) * 32767 / (H - 1))}}])

def btn(down, which="left"):
    qmp("input-send-event", events=[{"type": "btn", "data": {"down": down, "button": which}}])

def keys(names, down):
    qmp("input-send-event", events=[{"type": "key", "data": {"down": down, "key": {"type": "qcode", "data": k}}} for k in names])

PLAIN = {" ": "spc", ".": "dot", ",": "comma", "/": "slash", "-": "minus", "=": "equal",
         ";": "semicolon", "'": "apostrophe", "[": "bracket_left", "]": "bracket_right",
         "\\": "backslash", "`": "grave_accent"}
SHIFTED = {"!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8",
           "(": "9", ")": "0", "_": "minus", "+": "equal", ":": "semicolon", '"': "apostrophe",
           "<": "comma", ">": "dot", "?": "slash", "{": "bracket_left", "}": "bracket_right",
           "|": "backslash", "~": "grave_accent"}

def type_text(text):
    text = text.replace("\\n", "\n").replace("\\t", "\t")
    for ch in text:
        if ch == "\n": combo = ["ret"]
        elif ch == "\t": combo = ["tab"]
        elif ch.isalpha() and ch.isupper(): combo = ["shift", ch.lower()]
        elif ch.isalnum(): combo = [ch]
        elif ch in PLAIN: combo = [PLAIN[ch]]
        elif ch in SHIFTED: combo = ["shift", SHIFTED[ch]]
        else: continue
        keys(combo, True); time.sleep(0.02); keys(list(reversed(combo)), False); time.sleep(0.03)

shots_dir = os.path.abspath(sys.argv[2])

def look():
    qmp("screendump", filename=f"{shots_dir}/.look"); time.sleep(0.5)
    with open(f"{shots_dir}/.look", "rb") as p:
        return p.read()[15:]

def moved(a, b):
    """Pixels that differ. A blinking cursor is 20, a new setup page 12,000 or more."""
    if len(a) != len(b):
        return 1 << 30
    return sum(1 for i in range(0, len(a) - 2, 3) if a[i:i+3] != b[i:i+3] and abs(a[i] - b[i]) + abs(a[i+1] - b[i+1]) + abs(a[i+2] - b[i+2]) > 40)

def steady(limit):
    end, a = time.time() + limit, look()
    while time.time() < end:
        time.sleep(8); b = look()
        if moved(a, b) < 300:
            return b
        a = b
    print("  still changing", flush=True); return a

def press(limit, what):
    before = steady(limit)
    for n in range(3):
        if what[0] == "click":
            pos(what[1], what[2]); time.sleep(3); btn(True); time.sleep(0.3); btn(False)
        else:
            keys(what[1:], True); time.sleep(0.3); keys(what[1:], False)
        end = time.time() + limit
        while time.time() < end:
            time.sleep(5)
            if moved(before, look()) > 8000:
                steady(limit); print(f"  new page (try {n + 1})", flush=True); return
    print("  NO new page", flush=True)

for line in open(sys.argv[1]):
    p = line.split()
    if not p or p[0].startswith("#"):
        continue
    c, a = p[0], p[1:]
    print(">", line.strip(), flush=True)
    if c == "move":
        pos(*a); time.sleep(0.15)
    elif c in ("click", "dclick"):
        pos(a[0], a[1]); time.sleep(0.2)
        which = a[2] if len(a) > 2 else "left"
        for _ in range(2 if c == "dclick" else 1):
            btn(True, which); time.sleep(0.06); btn(False, which); time.sleep(0.08)
    elif c == "down":
        pos(*a); time.sleep(0.1); btn(True)
    elif c == "up":
        pos(*a); time.sleep(0.1); btn(False)
    elif c == "key":
        keys(a, True); time.sleep(0.08); keys(list(reversed(a)), False)
    elif c == "hold":
        keys(a, True)
    elif c == "release":
        keys(a, False)
    elif c == "type":
        type_text(line.rstrip("\n").split(" ", 1)[1] if " " in line.strip() else "")
    elif c == "wait":
        time.sleep(float(a[0]))
    elif c == "steady":
        steady(float(a[0]))
    elif c == "press":
        press(float(a[0]), a[1:])
    elif c == "shot":
        qmp("screendump", filename=f"{shots_dir}/{a[0]}.ppm")
        time.sleep(0.3)
