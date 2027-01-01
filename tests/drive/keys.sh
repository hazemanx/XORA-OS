#!/bin/bash
# The drive's keys, with the real password tools, inside the XORA image. The
# "drive" is a file. Nothing here touches the machine it runs on.
set -uo pipefail
BAD=0; ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
yes_() { if "${@:2}"; then ok "$1"; else bad "$1"; fi; }; no_() { if "${@:2}"; then bad "$1"; else ok "$1"; fi; }
H=/usr/libexec/xora/drive-lock; export XORA_TEST=1
cp -r /w/system_files/usr/. /usr/; bash /w/build_files/85-drive-lock.sh > /tmp/b.log 2>&1 || { cat /tmp/b.log; exit 1; }; grep -A30 '^== ' /tmp/b.log | grep -v '^+'
D=/tmp/drive.img; truncate -s 64M $D; mkdir -p /tmp/bootp; printf 'one-time-%s' $RANDOM > /run/xora-drive-key
cryptsetup -q luksFormat --type luks2 --pbkdf-memory 65536 --iter-time 200 --key-file /run/xora-drive-key $D
opens() { printf '%s' "$1" | cryptsetup open --test-passphrase --key-file - $D 2> /dev/null; }
slots() { cryptsetup luksDump --dump-json-metadata $D | python3 -c 'import json,sys;print(len(json.load(sys.stdin)["keyslots"]))'; }
st() { $H status | python3 -c "import json,sys;d=json.load(sys.stdin);print(d.get('$1'))"; }
[[ "$(st locked)" == False ]] && ok "an unlocked computer says so" || bad "status before"
useradd -m ana; echo 'ana:first password' | xorapass && ok "passwords still work with no lock" || bad "chpasswd without a lock"
$H install $D / /tmp/bootp; python3 - <<'P'
import json; p = "/var/lib/xora/drive/state.json"; s = json.load(open(p)); s["boot"] = "/tmp/bootp"; json.dump(s, open(p, "w"))
P
ONCE="$(cat /run/xora-drive-key)"
yes_ "the one-time key opens it on the first start" opens "$ONCE"
[[ "$(st firstStart)" == True && "$(slots)" == 2 ]] && ok "waiting for the first password" || bad "state after install: $($H status), $(slots) keys"
[[ "$(stat -c '%a %U' /var/lib/xora/drive/key /tmp/bootp/xora-first-start.key | sort -u)" == "600 root" ]] && ok "only the system can read the keys" || bad "modes"
echo 'ana:My Ünusual pass:1' | xorapass
yes_ "the password from the welcome screens opens the drive" opens 'My Ünusual pass:1'
no_ "the one-time key is dead" opens "$ONCE"; no_ "and gone from the start-up partition" test -e /tmp/bootp/xora-first-start.key
no_ "a wrong password doesn't open it" opens 'My Unusual pass:1'; no_ "an empty one doesn't either" opens ''
[[ "$(st firstStart) $(st behind)" == "False []" ]] && ok "in step with the sign-in password" || bad "state: $($H status)"
echo 'ana:second one 22' | xorapass; yes_ "a changed password opens it" opens 'second one 22'; no_ "the old one stops" opens 'My Ünusual pass:1'; [[ "$(slots)" == 2 ]] && ok "no keys left over" || bad "$(slots) keys"
# In Terminal, through PAM.
passwd --stdin ana <<< 'typed in terminal 9' > /dev/null 2>&1 || true; yes_ "a change in Terminal reaches the drive" opens 'typed in terminal 9'
# As Settings does it: only the stored form changes, so the drive has to catch up at the next sign-in.
usermod -p "$(openssl passwd -6 'from settings 3')" ana; [[ "$(st behind)" == "['ana']" ]] && ok "notices a change made in Settings" || bad "behind: $(st behind)"
useradd -m other; echo 'other:x' > /dev/null
auth() { printf '%s\0' "$2" | PAM_USER="$1" PAM_TYPE=auth $H signed-in; }
auth ana 'from settings 3'; yes_ "catches up at the next sign-in" opens 'from settings 3'; no_ "and drops the old one" opens 'typed in terminal 9'
auth ana 'from settings 3'; [[ "$(slots)" == 2 ]] && ok "signing in again changes nothing" || bad "$(slots) keys"
# The whole way, through each sign-in's own rules.
authselect apply-changes; grep -c pam_exec /etc/authselect/postlogin; for svc in plasmalogin login; do
usermod -p "$(openssl passwd -6 "by way of $svc")" ana; python3 /w/tests/drive/signin.py $svc ana "by way of $svc"; yes_ "signing in with $svc reaches the drive" opens "by way of $svc"; done
usermod -p "$(openssl passwd -6 'from settings 3')" ana; auth ana 'from settings 3'
K="$($H newkey | python3 -c 'import json,sys;print(json.load(sys.stdin)["key"])')"; echo "key looks like $(sed 's/[0-9A-Z]/#/g' <<< "$K")"
printf '%s\n%s\n' "$K" WRONGEND | { $H recovery || true; } | grep -q "doesn't match" && ok "the end has to match" || bad "recovery check"; no_ "nothing was added yet" opens "$K"
E8="$(tail -c 10 <<< "$K")"; printf '%s\n%s\n' "$K" "${E8,,}" | $H recovery; yes_ "the recovery key opens it" opens "$K"
K2="$($H newkey | python3 -c 'import json,sys;print(json.load(sys.stdin)["key"])')"; printf '%s\n%s\n' "$K2" "$(tail -c 10 <<< "$K2")" | $H recovery > /dev/null; yes_ "a new recovery key works" opens "$K2"; no_ "and replaces the old one" opens "$K"
echo 'other:someone else 4' | xorapass; yes_ "a second person's password opens it too" opens 'someone else 4'; $H forget other; no_ "until their account is gone" opens 'someone else 4'
$H forget ana; yes_ "the last person is never locked out" opens 'from settings 3'
echo 'root:rootpass99' | xorapass; no_ "the system's own accounts aren't a way in" opens 'rootpass99'
{ su ana -c "$H recovery < /dev/null" || true; } | grep -q "Only the system" && ok "a normal program can't touch it" || bad "ran as a person"
su ana -c 'cat /var/lib/xora/drive/key' 2> /dev/null && bad "a person can read the key" || ok "or read its key"
su ana -c 'ps axww' > /dev/null; grep -rqF 'from settings 3' /var/lib/xora /run/xora-* 2> /dev/null && bad "the password is written down somewhere" || ok "no password is written down"
[[ -z "$(ls /run/xora-?* 2> /dev/null | grep -v drive-key)" ]] && ok "nothing left in memory" || bad "left: $(ls /run/xora-*)"
mv $D $D.gone; echo 'ana:drive is missing' | xorapass && ok "a fault never stops a password change" || bad "chpasswd failed"
exit $BAD
