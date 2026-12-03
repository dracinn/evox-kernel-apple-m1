#!/usr/bin/env bash
# sync-upstream.sh — rebase the aurora-android/j313 branch onto a new
# pinned Aurora kernel revision.
set -euo pipefail
KROOT="${KROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$KROOT/upstream"
echo "fetching aurora-silicon/linux..."
git fetch origin
echo "checkout pinned revision from manifest/pinned-revisions.xml"
echo "TODO: parse revision, create/reset branch aurora-android/j313, reapply series"
