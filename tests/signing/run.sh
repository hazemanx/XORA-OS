#!/bin/bash
# Throwaway keys and a pretend update server: does XORA refuse what it should?
#   run.sh IMAGE
set -uo pipefail
I="$1"; BAD=0; W=$(mktemp -d); cd "$(dirname "$0")/../.."; R=$PWD
ok() { echo "ok    $*"; }; bad() { echo "FAIL  $*"; BAD=1; }
export COSIGN_PASSWORD=""; for k in xora xora-spare stranger; do (cd $W && cosign generate-key-pair --output-key-prefix $k 2> /dev/null); done
podman run -d --name reg --network host docker.io/library/registry:2 > /dev/null; sleep 3
L=localhost:5000/xora-os-test; N=ghcr.io/hazemanx/xora-os-test
for t in unsigned stranger signed spare wrongname; do
  printf 'FROM scratch\nLABEL t=%s\nCOPY LICENSE /\n' $t | podman build -q -t $L:$t -f - . > /dev/null && podman push -q --tls-verify=false --digestfile $W/$t $L:$t
done
sign() { cosign sign -y --new-bundle-format=false --use-signing-config=false --tlog-upload=false --allow-insecure-registry --key $W/$2.key --sign-container-identity "$3" $L@$(cat $W/$1) 2>&1 | tail -2; }
sign stranger stranger $N; sign signed xora $N; sign spare xora-spare $N; sign wrongname xora ghcr.io/someone/else
mkdir -p $W/k/keys $W/k/parts; cp $W/xora.pub $W/xora-spare.pub $W/k/keys; cp build_files/parts/signing.sh $W/k/parts
cat > $W/in.sh <<'X'
bash /k/parts/signing.sh > /tmp/log 2>&1 || cat /tmp/log
printf '[[registry]]\nprefix = "ghcr.io/hazemanx"\nlocation = "localhost:5000"\ninsecure = true\n' > /etc/containers/registries.conf.d/99-test.conf
echo
cat /etc/containers/registries.d/*.yaml | grep -v '#'; curl -s localhost:5000/v2/xora-os-test/tags/list; skopeo --debug copy docker://ghcr.io/hazemanx/xora-os-test:signed dir:/tmp/o1 2>&1 | grep -iE 'sigstore|attach|signature|lookaside' | head -20
# The same helper bootc uses to fetch updates.
for t in unsigned stranger signed spare wrongname; do
  rm -rf /tmp/o; if skopeo copy docker://ghcr.io/hazemanx/xora-os-test:$t dir:/tmp/o > /tmp/e 2>&1; then echo "$t: taken"; else echo "$t: refused, $(tail -1 /tmp/e | cut -c1-260)"; fi
done
# Everything else people download still works.
skopeo inspect --no-tags docker://docker.io/library/registry:2 > /dev/null && echo "others: fine"
X
podman run --rm --privileged --network host -v $W/k:/k:ro -v $W/in.sh:/in.sh:ro "$I" bash /in.sh | tee $W/out
for t in unsigned stranger wrongname; do grep -q "^$t: refused" $W/out && ok "$t update refused" || bad "$t update was taken"; done
for t in signed spare; do grep -q "^$t: taken" $W/out && ok "$t update taken" || bad "$t update refused"; done
exit $BAD
