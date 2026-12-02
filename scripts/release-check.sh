#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# release-check.sh  -  post-release check after Lifecycle Center deployed to an org
#
# Usage:   ./scripts/release-check.sh <uat|prod>
# Example: ./scripts/release-check.sh uat
#
# Lifecycle Center deploys the metadata. This does the two things after it
# that every release of the story needs (the same two steps the CLI setup's
# promote script does after its deploy):
#   1. assign the Account_Health_User permission set to the release user
#   2. run the post-release smoke check (scripts/smoke.apex):
#      3 open cases and no recent win must give a score of 50
# Writes a log to reports/release-check-<org>-<timestamp>.log
# Exit code 0 = RELEASE CHECK PASSED, anything else = RELEASE CHECK FAILED.
# ---------------------------------------------------------------------------

TARGET="$1"
case "$TARGET" in
  uat|prod) ;;
  *) echo "Usage: ./scripts/release-check.sh <uat|prod>"; exit 2 ;;
esac

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 2
mkdir -p reports
LOG="reports/release-check-$TARGET-$(date +%Y%m%d-%H%M%S).log"

check() {
  echo "=================================================================="
  echo " RELEASE CHECK for $TARGET   ($(date '+%Y-%m-%d %H:%M:%S'))"
  echo " Run by: $(git config user.name) <$(git config user.email)>"
  echo "=================================================================="

  echo ""
  echo "== Step 1 of 2: assign permission set Account_Health_User =="
  OUT="$(sf org assign permset --name Account_Health_User --target-org "$TARGET" 2>&1)"
  if echo "$OUT" | grep -qi "not found\|no permission set\|INVALID"; then
    echo "Permission set Account_Health_User is not in $TARGET."
    echo "$OUT" | tail -n 3
    return 1
  fi
  echo "(Assigned, or it was already assigned. That is fine.)"

  echo ""
  echo "== Step 2 of 2: post-release smoke check =="
  SMOKE="$(sf apex run --file scripts/smoke.apex --target-org "$TARGET" 2>&1)"
  echo "$SMOKE" | grep -E 'SMOKE (PASSED|FAILED)|Error|Exception' | head -n 5 || true
  if echo "$SMOKE" | grep -q 'SMOKE PASSED'; then
    echo "Smoke check PASSED."
    return 0
  fi
  echo "Smoke check FAILED. Full output:"
  echo "$SMOKE"
  return 1
}

check 2>&1 | tee "$LOG"
STATUS="${PIPESTATUS[0]}"
echo ""
if [ "$STATUS" = "0" ]; then
  echo "RELEASE CHECK PASSED: the Account Health Score works in $TARGET. Log: $LOG" | tee -a "$LOG"
else
  echo "RELEASE CHECK FAILED in $TARGET. Log: $LOG" | tee -a "$LOG"
fi
exit "$STATUS"
