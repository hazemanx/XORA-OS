#!/bin/bash
# Nearby: two pretend computers on one network, each with its own identity.
set -u
N="$(realpath "${1:-system_files/usr/libexec/xora/nearby}")"; W="$(mktemp -d)"; BAD=0
ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
export XORA_NEARBY_TEST=1
side() { local s="$1"; shift; env XDG_CONFIG_HOME="$W/$s/c" XDG_RUNTIME_DIR="$W/$s/r" XORA_NEARBY_INBOX="$W/$s/in" XORA_NEARBY_PORT="$([[ $s == a ]] && echo 53417 || echo 53427)" "$N" "$@"; }
mkdir -p "$W"/{a,b}/{r,in}
jqp() { python3 -c "import json,sys; d=json.load(sys.stdin); print($1)" 2>/dev/null; }
side a name "Anna" > /dev/null; side b name "Ben's laptop" > /dev/null
for _ in $(seq 20); do P="$(side a status | jqp "[p['id'] for p in d['people'] if p['name']==\"Ben's laptop\"][0]")"; side b status > /dev/null; [[ -n "$P" ]] && break; sleep 0.5; done
[[ -n "$P" ]] && ok "they find each other" || { bad "nobody found"; cat "$W"/*/r/xora-nearby/log; }
state() { side "$1" status | jqp "[(j['state'], j['message']) for j in d['jobs']][0]"; }
until_state() { for _ in $(seq 100); do [[ "$(state "$1")" == *"'$2'"* ]] && return 0; sleep 0.2; done; echo "  last: $(state "$1")"; return 1; }
yes_b() { for _ in $(seq 50); do J="$(side b status | jqp "[j['id'] for j in d['jobs'] if j['state']=='asking'][0]")"; [[ -n "$J" ]] && break; sleep 0.1; done; side b answer "$J" "$1" > /dev/null; }
head -c 60000000 /dev/urandom > "$W/big file.bin"; mkdir -p "$W/Trip/day 1"; echo hi > "$W/Trip/day 1/ünï.txt"; echo note > "$W/note.txt"
side a send "$P" original "$W/big file.bin" "$W/Trip" "$W/note.txt" > /dev/null; sleep 1
[[ -z "$(ls "$W/b/in")" ]] && ok "nothing arrives before they say yes" || bad "arrived without a yes"
yes_b accept; until_state a sent && until_state b received && cmp "$W/big file.bin" "$W/b/in/big file.bin" && cmp "$W/Trip/day 1/ünï.txt" "$W/b/in/Trip/day 1/ünï.txt" && ok "files and a folder arrive identical" || bad "transfer"
side a send "$P" original "$W/note.txt" > /dev/null; yes_b accept; until_state a sent; [[ -f "$W/b/in/note 2.txt" ]] && ok "a second copy never overwrites the first" || bad "overwrote"
side a send "$P" original "$W/note.txt" > /dev/null; yes_b decline; until_state a failed && [[ "$(state a)" == *"said no"* ]] && ok "saying no is respected" || bad "decline"
side a text "$P" "hello there" > /dev/null; for _ in $(seq 20); do [[ "$(side b status)" == *"hello there"* ]] && break; sleep 0.2; done; [[ "$(side b status)" == *"hello there"* ]] && ok "messages arrive" || bad "message"
# Someone hostile on the network.
python3 - "$W" <<'PY'
import http.client, ssl, json, sys, threading, subprocess, time, os
W = sys.argv[1]; c = ssl._create_unverified_context()
def post(path, body, raw=None):
    h = http.client.HTTPSConnection("127.0.0.1", 53427, context=c, timeout=20)
    h.request("POST", "/api/localsend/v2/" + path, raw if raw is not None else json.dumps(body)); r = h.getresponse(); return r.status, r.read()
info = {"alias": "Mallory", "version": "2.1", "fingerprint": "X", "port": 1, "protocol": "https", "deviceType": "desktop"}
print("ok    a made-up ticket is refused" if post("upload?sessionId=x&fileId=y&token=z", None, b"boo")[0] == 403 else "FAIL  accepted")
print("ok    junk is refused" if post("prepare-upload", None, b"[1,2")[0] == 400 else "FAIL  junk")
res = {}
def go(): res["r"] = post("prepare-upload", {"info": info, "files": {"1": {"id": "1", "fileName": "../../../../.bashrc", "size": 3, "fileType": "x"}}})
t = threading.Thread(target=go); t.start()
env = dict(os.environ, XDG_CONFIG_HOME=W+"/b/c", XDG_RUNTIME_DIR=W+"/b/r", XORA_NEARBY_INBOX=W+"/b/in", XORA_NEARBY_PORT="53427")
N = os.path.realpath("system_files/usr/libexec/xora/nearby")
for _ in range(50):
    j = [j for j in json.loads(subprocess.check_output([N, "status"], env=env))["jobs"] if j["state"] == "asking"]
    if j: break
    time.sleep(.1)
subprocess.check_output([N, "answer", j[0]["id"], "accept"], env=env); t.join()
a = json.loads(res["r"][1]); s = post(f"upload?sessionId={a['sessionId']}&fileId=1&token={a['files']['1']}", None, b"abcdef")
print("ok    more than was announced is refused" if s[0] == 500 else "FAIL  oversize"); 
s = post(f"upload?sessionId={a['sessionId']}&fileId=1&token={a['files']['1']}", None, b"abc")
print("ok    a sneaky file name can't leave Downloads" if s[0] == 200 and os.path.exists(W+"/b/in/.bashrc") and not any(f.endswith('.part') for f in os.listdir(W+"/b/in")) else "FAIL  escaped")
PY
side a formats a.png b.jpg | grep -q onepdf && ! side a formats a.png | grep -q docpdf && side a formats a.docx | grep -q docpdf && ok "Send as only offers what makes sense" || bad "formats"
for s in a b; do side $s stop > /dev/null; done; sleep 1; pgrep -f "$N serve" && bad "still running" || ok "stops when asked"
rm -rf "$W"; exit $BAD
