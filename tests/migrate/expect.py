"""Checks a Migration report of the pretend PC against what was put on it.
   expect.py STATUS.json x86_64|aarch64"""
import json, sys
s = json.load(open(sys.argv[1])); r, arm, bad = s["report"], sys.argv[2] == "aarch64", 0
def ok(what, want, got):
    global bad
    print(("PASS  " if want == got else "FAIL  ") + what + ("" if want == got else f": wanted {want}, got {got}")); bad += want != got
ok("knows it's Windows, and whose", ("Windows", ["Sam"]), (r.get("system"), r.get("people")))
ok("counts files, not hidden ones", {"Documents": 5, "Photos": 5, "Music": 2, "Videos": 1, "Other files": 3}, {k["name"]: k["count"] for k in r.get("kinds", [])})
ok("photos add up to the byte", 512000, next((k["size"] for k in r.get("kinds", []) if k["name"] == "Photos"), 0))
ok("one OneDrive file is only online", 1, r.get("away"))
ok("the OneDrive file kept on the computer counts as a normal one", 0, r.get("held"))
ok("nothing unreadable", 0, r.get("unread"))
g = {a["name"]: a["group"] for a in r.get("apps", [])}
no = "no"; part = "partly"
want = {"7-Zip": "works", "Notepad++": "works", "Visual Studio Code": "works", "Google Chrome": g.get("Google Chrome"), "Adobe Photoshop": part, "Adobe Premiere Pro": no,
        "Word, Excel and PowerPoint": part, "QuickBooks Desktop": no, "LockDown Browser and exam apps": no, "WhatsApp": part, "Bob's Inventory": "untested",
        "Zoom": part if arm else "works", "Steam": part if arm else "works", "Discord": part if arm else "works", "Spotify": part if arm else "works"}
ok("every app, and only the apps", want, g)
ok("Chrome has an answer", True, g.get("Google Chrome") in ("works", "partly"))
ok("work files point at their apps", {"Adobe Photoshop": 2, "QuickBooks Desktop": 1, "Word, Excel and PowerPoint": 1, "Apple Music and iTunes": 1}, {w["app"]: w["count"] for w in r.get("work", [])})
sys.exit(bool(bad))
