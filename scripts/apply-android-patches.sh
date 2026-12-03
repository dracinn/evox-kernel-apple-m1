#!/usr/bin/env bash
# apply-android-patches.sh — apply android-patches/*.patch to the upstream
# checkout in order, aborting on the first failure.
set -euo pipefail
KROOT="${KROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$KROOT/upstream"
shopt -s nullglob
for p in "$KROOT"/patches/*.patch; do
    echo "applying $(basename "$p")"
    git apply --check "$p" && git apply "$p"
done
