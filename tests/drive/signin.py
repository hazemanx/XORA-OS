#!/usr/bin/python3
"""Signs in through a program's own PAM rules, the way the sign-in screen does.
   signin.py SERVICE USER PASSWORD"""
import ctypes as c, sys
pam, libc = c.CDLL("libpam.so.0"), c.CDLL(None)
libc.calloc.restype = c.c_void_p; libc.strdup.restype = c.c_void_p
class Msg(c.Structure): _fields_ = [("style", c.c_int), ("msg", c.c_char_p)]
class Resp(c.Structure): _fields_ = [("resp", c.c_void_p), ("code", c.c_int)]
CONV = c.CFUNCTYPE(c.c_int, c.c_int, c.POINTER(c.POINTER(Msg)), c.POINTER(c.c_void_p), c.c_void_p)
class Conv(c.Structure): _fields_ = [("conv", CONV), ("data", c.c_void_p)]
def talk(n, msgs, out, _):
    a = libc.calloc(n, c.sizeof(Resp)); r = c.cast(a, c.POINTER(Resp))
    for i in range(n):
        m = msgs[i].contents; print("  asked:", m.style, m.msg)
        if m.style in (1, 2): r[i].resp = libc.strdup(sys.argv[3].encode())
    out[0] = a; return 0
h, conv = c.c_void_p(), Conv(CONV(talk), None)
assert pam.pam_start(sys.argv[1].encode(), sys.argv[2].encode(), c.byref(conv), c.byref(h)) == 0
r = pam.pam_authenticate(h, 0); print("  result:", r); pam.pam_end(h, r); sys.exit(r != 0)
