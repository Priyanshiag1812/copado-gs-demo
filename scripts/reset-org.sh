#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# reset-org.sh  -  put one org back to the baseline (no demo components)
#
# Usage:   ./scripts/reset-org.sh <org-alias>
# Example: ./scripts/reset-org.sh dev
#
# Removes everything the demo stories can add (main, teammate and bad story, RE2):
#   permission set assignments -> permission set + LWC -> Apex classes
#   -> baseline Account layout -> custom fields
# "No ... found" warnings are normal: it means that part was already gone.
# Run by a person only. Never by Claude during a recorded run.
# ---------------------------------------------------------------------------
set -e

ORG="$1"
if [ -z "$ORG" ]; then
  echo "Usage: ./scripts/reset-org.sh <org-alias>"
  exit 2
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
. "$ROOT/scripts/sf-helpers.sh"

if ! git rev-parse -q --verify "refs/tags/baseline" > /dev/null; then
  echo "The 'baseline' Git tag does not exist yet. Finish setup Part 6 first."
  exit 2
fi

echo "=== Resetting org '$ORG' to baseline ==="

echo "[1/5] Removing permission set assignments"
sf apex run --file scripts/reset/unassign.apex --target-org "$ORG" > /dev/null 2>&1 || true

echo "[2/5] Deleting the permission set and the LWC"
sf_deploy --manifest manifest/empty/package.xml \
  --post-destructive-changes manifest/reset/step1-destructiveChanges.xml \
  --target-org "$ORG" --ignore-warnings --wait 30

echo "[3/5] Deleting the Apex classes"
sf_deploy --manifest manifest/empty/package.xml \
  --post-destructive-changes manifest/reset/step2-destructiveChanges.xml \
  --target-org "$ORG" --ignore-warnings --wait 30

echo "[4/5] Restoring the baseline Account layout"
TMP="$(mktemp -d)"
git worktree add --detach "$TMP/baseline" baseline > /dev/null 2>&1
( cd "$TMP/baseline" && sf_deploy --source-dir force-app/main/default/layouts \
    --target-org "$ORG" --wait 30 )
git worktree remove --force "$TMP/baseline"
rm -rf "$TMP"

echo "[5/5] Deleting the demo custom fields"
sf_deploy --manifest manifest/empty/package.xml \
  --post-destructive-changes manifest/reset/step3-destructiveChanges.xml \
  --target-org "$ORG" --ignore-warnings --wait 30

echo "=== Org '$ORG' is back at baseline ==="
