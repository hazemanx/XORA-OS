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
  reach S WORDS [| click X Y] [| key K]
                      wait until WORDS can be read on the screen, S seconds at
                      most, doing the click or key until they are. For slow,
                      emulated computers. Stops the whole tour if they never come.
  shot NAME           save a picture as NAME.ppm
  # ...               comment
"""
import json, os, re, socket, subprocess, sys, time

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

def read():
    """The words on the screen, read from a picture of it."""
    f = f"{shots_dir}/.look"
    qmp("screendump", filename=f); time.sleep(0.5)
    png = subprocess.run(["convert", "ppm:" + f, "-colorspace", "Gray", "-negate", "-resize", "200%", "-level", "0%,70%", "png:-"], capture_output=True).stdout
    return " ".join(subprocess.run(["tesseract", "-", "-", "--psm", "11"], input=png, capture_output=True).stdout.decode(errors="replace").split())

def reach(limit, words, act):
    start, last = time.time(), 0
    while True:
        seen = read()
        if re.search(words, seen, re.I):
            print(f"  there after {time.time() - start:.0f} s", flush=True); return
        if time.time() - start > limit:
            print(f"  STUCK. On the screen: {seen[:300]}", flush=True); sys.exit(1)
        if act and time.time() - last > 240:
            last = time.time()
            if act[0] == "click":
                pos(act[1], act[2]); time.sleep(2); btn(True); time.sleep(0.3); btn(False)
            else:
                keys(act[1:], True); time.sleep(0.3); keys(act[1:], False)
        time.sleep(8)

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
    elif c == "reach":
        words, _, act = line.split(None, 2)[2].partition(" | ")
        reach(float(a[0]), words.strip(), act.split())
    elif c == "shot":
        qmp("screendump", filename=f"{shots_dir}/{a[0]}.ppm")
        time.sleep(0.3)
