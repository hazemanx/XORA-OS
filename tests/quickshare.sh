#!/bin/bash
# Quick Share between two pretend devices: PIN shown on both sides, nothing
# moves before a yes, files arrive identical, a no is respected.
B="$1"; W="$(mktemp -d)"; BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
mkdir -p "$W/a" "$W/b"; mkfifo "$W/ai" "$W/bi"
XORA_QUICKSHARE_PORT=47001 "$B" "Anna" "$W/a" < "$W/ai" > "$W/ao" 2> "$W/ae" & exec 3> "$W/ai"
XORA_QUICKSHARE_PORT=47002 "$B" "Ben" "$W/b" < "$W/bi" > "$W/bo" 2> "$W/be" & exec 4> "$W/bi"
sleep 3; head -c 30000000 /dev/urandom > "$W/video.bin"; echo hi > "$W/note.txt"
last() { python3 - "$W/$1" "$2" <<'PY'
import json,sys
r=[json.loads(l) for l in open(sys.argv[1])]; r=[m for m in r if m["ev"]=="transfer"]
if sys.argv[2]=="ids": print(next((m["id"] for m in reversed(r) if m["state"]=="WaitingForUserConsent"),""))
elif sys.argv[2]=="states": print(" ".join(dict.fromkeys(str(m["state"]) for m in r)))
elif sys.argv[2]=="pin": print(next((m["meta"]["pin_code"] for m in reversed(r) if m.get("meta") and m["meta"].get("pin_code")),""))
elif sys.argv[2]=="who": print(next((m["meta"]["source"]["name"] for m in reversed(r) if m.get("meta") and m["meta"].get("source")),""))
PY
}
echo "{\"cmd\":\"send\",\"id\":\"127.0.0.1:47002\",\"name\":\"Ben\",\"addr\":\"127.0.0.1:47002\",\"files\":[\"$W/video.bin\",\"$W/note.txt\"]}" >&3
for _ in $(seq 40); do ID="$(last bo ids)"; [[ -n "$ID" ]] && break; sleep 0.25; done
[[ -n "$ID" ]] && ok "Ben is asked first; it's from $(last bo who)" || { bad "no request"; cat "$W"/?e "$W"/?o; }
[[ -n "$(last ao pin)" && "$(last ao pin)" == "$(last bo pin)" ]] && ok "same code on both sides ($(last bo pin))" || bad "codes differ: $(last ao pin) $(last bo pin)"
[[ -z "$(ls "$W/b")" ]] && ok "nothing arrives before a yes" || bad "arrived early"
echo "{\"cmd\":\"answer\",\"id\":\"$ID\",\"action\":\"accept\"}" >&4
for _ in $(seq 100); do [[ "$(last bo states)" == *Finished* ]] && break; sleep 0.3; done
cmp "$W/video.bin" "$W/b/video.bin" && cmp "$W/note.txt" "$W/b/note.txt" && ok "files arrive identical" || { bad "files"; last ao states; last bo states; tail -5 "$W"/?e; }
echo "{\"cmd\":\"send\",\"id\":\"127.0.0.1:47002\",\"name\":\"Ben\",\"addr\":\"127.0.0.1:47002\",\"files\":[\"$W/note.txt\"]}" >&3
for _ in $(seq 40); do I2="$(last bo ids)"; [[ -n "$I2" && "$I2" != "$ID" ]] && break; sleep 0.25; done
echo "{\"cmd\":\"answer\",\"id\":\"$I2\",\"action\":\"reject\"}" >&4; sleep 3
[[ "$(ls "$W/b" | wc -l)" == 2 ]] && ok "a no is respected (sender sees: $(last ao states))" || bad "arrived anyway"
ps -o rss,nlwp,args -C xora-quickshare | cut -c1-80; exec 3>&- 4>&-; sleep 1; pgrep xora-quickshare && bad "still running" || ok "quits with Nearby"
rm -rf "$W"; exit $BAD
