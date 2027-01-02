#!/usr/bin/python3
"""Stage 0 only: proves the route, not the finished feature.
  link.py share PORT FOLDER ME TRUSTED [write]     offers FOLDER to one trusted certificate
  link.py open HOST PORT MOUNTPOINT ME TRUSTED     shows it here as a normal folder
ME is a folder with key.pem and cert.pem; TRUSTED is the other side's cert.pem."""
import os, selectors, socket, ssl, subprocess, sys, tempfile, threading
SFTP = "/usr/libexec/openssh/sftp-server"; BIG = 262144


def der(path):
    with open(path) as f:
        return ssl.PEM_cert_to_DER_cert(f.read())


def context(server, me, trusted):
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER if server else ssl.PROTOCOL_TLS_CLIENT)
    c.minimum_version = c.maximum_version = ssl.TLSVersion.TLSv1_3
    c.check_hostname = False
    c.verify_mode = ssl.CERT_REQUIRED
    c.verify_flags |= ssl.VERIFY_X509_PARTIAL_CHAIN
    c.load_verify_locations(trusted)
    c.load_cert_chain(me + "/cert.pem", me + "/key.pem")
    return c


def join(tls, rfd, wfd):
    """One loop, no threads: a TLS connection may not be read and written at once."""
    for f in (rfd, wfd): os.set_blocking(f, False)
    tls.setblocking(False)
    out, inn = bytearray(), bytearray()         # to the network, to the program
    s = selectors.DefaultSelector(); want = False
    R, W = selectors.EVENT_READ, selectors.EVENT_WRITE
    def watch(f, ev):
        try: k = s.get_key(f)
        except KeyError: k = None
        if ev and not k: s.register(f, ev)
        elif ev and k.events != ev: s.modify(f, ev)
        elif not ev and k: s.unregister(f)
    while True:
        busy = False
        if len(inn) < 4 * BIG:
            try:
                d = tls.recv(BIG)
                if not d: return
                inn += d; busy = True
            except (ssl.SSLWantReadError, ssl.SSLWantWriteError): pass
        if inn:
            try: n = os.write(wfd, memoryview(inn)[:BIG]); del inn[:n]; busy = True
            except BlockingIOError: pass
        if len(out) < 4 * BIG:
            try:
                d = os.read(rfd, BIG)
                if not d: return
                out += d; busy = True
            except BlockingIOError: pass
        want = False
        if out:
            try: n = tls.send(memoryview(out)[:BIG]); del out[:n]; busy = True
            except ssl.SSLWantWriteError: want = True
            except ssl.SSLWantReadError: pass
        if busy: continue
        watch(tls, (R if len(inn) < 4 * BIG else 0) | (W if out or want else 0))
        watch(rfd, R if len(out) < 4 * BIG else 0)
        watch(wfd, W if inn else 0)
        s.select()


def helper(folder, write):
    """The file helper, walled in: the shared folder and /usr, nothing else."""
    who = tempfile.NamedTemporaryFile("w", suffix=".passwd"); who.write(f"me:x:{os.getuid()}:{os.getgid()}::/share:/bin/false\n"); who.flush()
    a = ["bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--clearenv", "--cap-drop", "ALL",
         "--ro-bind", "/usr", "/usr", "--symlink", "usr/lib64", "/lib64", "--symlink", "usr/lib", "/lib", "--symlink", "usr/bin", "/bin",
         "--dir", "/etc", "--ro-bind", who.name, "/etc/passwd", "--proc", "/proc", "--dev", "/dev",
         "--bind" if write else "--ro-bind", folder, "/share"]
    hide = os.path.join(folder, "XORA Backup")
    if os.path.isdir(hide): a += ["--tmpfs", "/share/XORA Backup", "--remount-ro", "/share/XORA Backup"]
    a += ["--chdir", "/share", SFTP, "-e", "-l", "ERROR", "-d", "/share"] + ([] if write else ["-R"])
    p = subprocess.Popen(a, stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0); p.who = who
    return p


def share(port, folder, me, trusted, write=False):
    c, known = context(True, me, trusted), der(trusted)
    l = socket.create_server(("0.0.0.0", int(port))); print("ready", flush=True)
    def one(raw):
        try:
            raw.settimeout(10); raw.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            tls = c.wrap_socket(raw, server_side=True)
            if tls.getpeercert(True) != known: return
        except (OSError, ssl.SSLError) as e: print("refused:", type(e).__name__, flush=True); return
        p = helper(folder, write)
        try: join(tls, p.stdout.fileno(), p.stdin.fileno())
        except OSError as e: print("ended:", e, flush=True)
        finally: p.kill(); p.wait(); tls.close()
    while True: threading.Thread(target=one, args=(l.accept()[0],), daemon=True).start()


def open_(host, port, where, me, trusted):
    raw = socket.create_connection((host, int(port)), 10); raw.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
    tls = context(False, me, trusted).wrap_socket(raw)
    if tls.getpeercert(True) != der(trusted): raise SystemExit("not the computer we know")
    p = subprocess.Popen(["sshfs", "-f", "-o", "passive,idmap=user,auto_cache", ":/share", where], stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0)
    try: join(tls, p.stdout.fileno(), p.stdin.fileno())
    finally: p.terminate(); subprocess.run(["fusermount3", "-uz", where], stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    {"share": share, "open": open_}[sys.argv[1]](*sys.argv[2:])
