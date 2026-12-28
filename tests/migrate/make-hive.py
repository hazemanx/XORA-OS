import sys, hivex
U = ["Microsoft", "Windows", "CurrentVersion", "Uninstall"]
def make(path, lists):
    h = hivex.Hivex(path, write=True)
    for top, apps in lists:
        n = h.root()
        for p in top + U:
            n = h.node_get_child(n, p) or h.node_add_child(n, p)
        for i, a in enumerate(apps):
            k = h.node_add_child(n, "{%04d}" % i if i % 2 else a["DisplayName"][:20].replace("\\", ""))
            h.node_set_values(k, [{"key": x, "t": 4 if isinstance(v, int) else 1,
                                   "value": v.to_bytes(4, "little") if isinstance(v, int) else (v + "\0").encode("utf-16-le")} for x, v in a.items()])
    h.commit(None)
def app(n, v="1.0", p="", **k): return {"DisplayName": n, "DisplayVersion": v, "Publisher": p, **k}
make(sys.argv[1], [([], [app("7-Zip 24.09 (x64)"), app("Notepad++ (64-bit x64)"), app("Google Chrome"), app("Adobe Photoshop 2025", "26.1", "Adobe Inc."),
    app("Adobe Premiere Pro 2025"), app("Microsoft 365 - en-us"), app("Microsoft Visual C++ 2022 X64 Minimum Runtime - 14.38"), app("Hidden part", SystemComponent=1),
    app("Security Update for Something (KB500123)"), app("NVIDIA Graphics Driver 560.94"), app("Zoom Workplace (64-bit)"), app("LockDown Browser OEM")]),
    (["WOW6432Node"], [app("QuickBooks Pro 2021"), app("Steam"), app("Bob's Inventory 3.2.1.7", "3.2.1.7", "Bob"), app("Google Chrome")])])
make(sys.argv[2], [(["Software"], [app("Discord"), app("Spotify"), app("Microsoft Visual Studio Code (User)")])])
