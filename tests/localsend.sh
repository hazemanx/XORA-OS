#!/bin/bash
# XORA Nearby against the real LocalSend (its own command-line version,
# compiled here from their source), both directions.
set -u
N="$(realpath system_files/usr/libexec/xora/nearby)"; W="$(mktemp -d)"; BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
git clone -q --depth 1 --branch "${LS_TAG:-main}" https://github.com/localsend/localsend.git "$W/ls" || exit 1
if command -v rustup-init > /dev/null; then rustup-init -y -q --default-toolchain none > /dev/null 2>&1; . "$HOME/.cargo/env"; fi
command -v cmake > /dev/null || dnf5 -y install -q cmake gcc-c++ > /dev/null 2>&1
(cd "$W/ls" && cargo build -q --release -p localsend-cli 2>&1 | tail -15); C="$W/ls/target/release/localsend-cli"
[[ -x "$C" ]] || { bad "their program didn't compile"; exit 1; }
mkdir -p "$W/x/r" "$W/x/in" "$W/l/in"
x() { env XDG_CONFIG_HOME="$W/x/c" XDG_RUNTIME_DIR="$W/x/r" XORA_NEARBY_INBOX="$W/x/in" "$N" "$@"; }
l() { env XDG_CONFIG_HOME="$W/l/c" LOCALSEND_ALIAS="Real LocalSend" LOCALSEND_PORT=53330 LOCALSEND_DESTINATION="$W/l/in" "$@"; }
x name "My XORA" > /dev/null; head -c 40000000 /dev/urandom > "$W/clip.mp4"; echo hi > "$W/hello.txt"
echo "== They send to XORA"
( l timeout 90 "$C" send --to "My XORA" "$W/clip.mp4" "$W/hello.txt" > "$W/l.out" 2>&1 ) &
for _ in $(seq 120); do J="$(x status | python3 -c "import json,sys; print(next((j['id'] for j in json.load(sys.stdin)['jobs'] if j['state']=='asking'),''))")"; [[ -n "$J" ]] && break; sleep 0.5; done
[[ -n "$J" ]] && ok "XORA asks: $(x status | python3 -c "import json,sys; j=json.load(sys.stdin)['jobs'][0]; print(j['who'],j['files'])")" || { bad "no request reached XORA"; tail -5 "$W/l.out"; }
x answer "$J" accept > /dev/null; wait; cmp "$W/clip.mp4" "$W/x/in/clip.mp4" && cmp "$W/hello.txt" "$W/x/in/hello.txt" && ok "files from the real LocalSend arrive identical" || { bad "receive"; tail -5 "$W/l.out"; x status; }
echo "== XORA sends to them"
cat > "$W/theirs.py" <<'PY'
import os, pty, select, sys, time
pid, fd = pty.fork()
if pid == 0: os.execv(sys.argv[1], [sys.argv[1]])
end = time.time() + 75; out = b""; said = 0
while time.time() < end:
    if select.select([fd], [], [], 0.3)[0]:
        try: out += os.read(fd, 65536)
        except OSError: break
    if time.time() - said > 1 and b"ccept" in out[-6000:]: os.write(fd, b"y"); said = time.time()
    if os.path.exists(sys.argv[2]): time.sleep(3); break
os.kill(pid, 9); open(sys.argv[3], "wb").write(out)
PY
( l python3 "$W/theirs.py" "$C" "$W/l/in/hello.txt" "$W/pty.out" ) &
for _ in $(seq 60); do P="$(x status | python3 -c "import json,sys; print(next((p['id'] for p in json.load(sys.stdin)['people'] if p['name']=='Real LocalSend'),''))")"; [[ -n "$P" ]] && break; sleep 0.5; done
[[ -n "$P" ]] && ok "XORA finds the real LocalSend" || bad "not found: $(x status)"
sleep 2; x send "$P" original "$W/clip.mp4" "$W/hello.txt"; wait
cmp "$W/clip.mp4" "$W/l/in/clip.mp4" && cmp "$W/hello.txt" "$W/l/in/hello.txt" && ok "files sent by XORA arrive identical" || { bad "send"; x status; tail -c 1500 "$W/pty.out" | cat -v; }
x status | cut -c1-900; x stop > /dev/null; rm -rf "$W"; exit $BAD
