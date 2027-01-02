#!/bin/bash
# Makes an image the one computers update to, signed first so that nobody ever
# sees it unsigned.   publish-signed.sh REPO FROM_TAG TO_TAG   (signed in to the registry)
# Needs the secret SIGNING_SECRET (and its password SIGNING_PASSWORD) once
# build_files/keys/xora.pub exists; without the keys it only copies.
set -euo pipefail
R="$1"; HERE="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -s "$HERE/build_files/keys/xora.pub" ]]; then
    [[ -n "${COSIGN_PRIVATE_KEY:-}" ]] || { echo "::error::XORA computers only take signed updates, and the signing key isn't here. Nothing was published."; exit 1; }
    D="$(skopeo inspect --no-tags --format '{{.Digest}}' "docker://$R:$2")"
    cosign sign -y --new-bundle-format=false --use-signing-config=false --tlog-upload=false --key env://COSIGN_PRIVATE_KEY "$R@$D"
    cosign verify --insecure-ignore-tlog=true --key "$HERE/build_files/keys/xora.pub" "$R@$D" > /dev/null
    skopeo copy --all --preserve-digests "docker://$R@$D" "docker://$R:$3"
else
    echo "::warning::no signing keys yet: published unsigned"
    skopeo copy --all "docker://$R:$2" "docker://$R:$3"
fi
