#!/usr/bin/env bash
set -euo pipefail

tool=$1
fixtures=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

status=0
"$tool" check-published "$fixtures/0.1.3.0-policy.json" --offline "$fixtures/0.1.3.0-responses.json" \
  >"$work/out" 2>"$work/err" || status=$?
if [[ $status != 1 || -s "$work/out" ]]; then
  cat "$work/out" "$work/err" >&2
  exit 1
fi
for href in \
  'manual/read-filing.md#read-a-complete-submission' \
  'manual/read-filing.md#legacy-links-displaying-0001txt' \
  'manual/downstream.md'; do
  grep -F -- "$href: Missing page HTTP 404" "$work/err"
done

"$tool" check-published "$fixtures/corrected-policy.json" --offline "$fixtures/corrected-responses.json"
"$tool" check-published "$fixtures/0.1.3.1-policy.json" --offline "$fixtures/0.1.3.1-responses.json"
