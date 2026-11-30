#!/usr/bin/env bash
# Check Spec.lean and write it as a web page and as Markdown (index.md) to
# <dir>/html-single (default: spec/_out).
set -euo pipefail
spec=$(cd "$(dirname "$0")" && pwd)
out=$(mkdir -p "${1:-$spec/_out}" && cd "${1:-$spec/_out}" && pwd)
# The Lake project and its Lean version are in formal/.
cd "$spec/../formal"
lake exe spec-html --output "$out"
python3 "$spec/strip_proof_states.py" "$out/html-single/index.html"
python3 "$spec/markdown.py" "$out/html-single/index.md"
echo "$out/html-single/index.html"
