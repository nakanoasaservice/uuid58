#!/usr/bin/env bash
# Check Spec.lean and write it as a web page to <dir>/html-single (default: spec/_out).
set -euo pipefail
spec=$(cd "$(dirname "$0")" && pwd)
out=$(mkdir -p "${1:-$spec/_out}" && cd "${1:-$spec/_out}" && pwd)
# The Lake project and its Lean version are in formal/.
cd "$spec/../formal"
lake exe spec-html --output "$out"
echo "$out/html-single/index.html"
