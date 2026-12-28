#!/bin/bash
# Makes the build report and keeps it on the ci-logs branch under builds/.
#   publish.sh NAME NUMBERS.json PARTS.tsv good|bad      (needs GH_TOKEN)
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; W="$(mktemp -d)"
for n in 1 2 3 4 5 6; do
    rm -rf "${W}/b"; git clone -q --depth 1 --branch ci-logs "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "${W}/b" || { sleep 5; continue; }
    python3 "${HERE}/report.py" "$1" "$2" "$3" "${W}/b/builds" "$4" "${GITHUB_SHA}" "${GITHUB_RUN_NUMBER}" > "${W}/report.md" || exit 0
    git -C "${W}/b" add -A; git -C "${W}/b" -c user.name="github-actions[bot]" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" commit -q -m "build report: $1 ${GITHUB_RUN_NUMBER}" || true
    git -C "${W}/b" push -q origin ci-logs && break; sleep $((n * 5))
done
tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}" < "${W}/report.md"
