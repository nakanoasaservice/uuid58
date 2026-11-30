#!/usr/bin/env bash
# Generate SPEC.md from Spec.lean. With --check, fail if SPEC.md is stale.
set -euo pipefail
spec=$(cd "$(dirname "$0")" && pwd)
# Resolve elan's toolchain from formal/lean-toolchain before changing directories.
lean="$(cd "$spec/../formal" && lean --print-prefix)/bin/lean"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cd "$spec"
"$lean" -DwarningAsError=true -o "$build/Spec.olean" Spec.lean
LEAN_PATH="$build" "$lean" --run Render.lean Spec.lean > "$build/SPEC.md"
if [[ "${1:-}" == --check ]]; then
  diff -u SPEC.md "$build/SPEC.md" ||
    { echo "spec/SPEC.md is stale. Run spec/render.sh and commit the result." >&2; exit 1; }
else
  cp "$build/SPEC.md" SPEC.md
fi
