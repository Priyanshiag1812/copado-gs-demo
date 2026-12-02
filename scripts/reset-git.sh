#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# reset-git.sh  -  put GitHub and your local copy back to the baseline
#
# Usage: ./scripts/reset-git.sh
#
# - main and uat (local and on GitHub) are set back to the 'baseline' tag
#   (main is the Production environment branch, uat the UAT environment branch)
# - every feature/*, release/* and gs-pipeline/* branch (Gearset promotion
#   branches) is deleted, local and on GitHub; their pull requests close
#   automatically and stay visible as evidence
# - uncommitted changes and untracked files are removed (reports/ is kept)
# Run by a person only. Never by Claude during a recorded run.
# ---------------------------------------------------------------------------
set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! git rev-parse -q --verify "refs/tags/baseline" > /dev/null; then
  echo "The 'baseline' Git tag does not exist yet. Finish setup Part 6 first."
  exit 2
fi

echo "=== Resetting Git to baseline ==="
git merge --abort > /dev/null 2>&1 || true
git fetch origin --prune --quiet

git checkout --quiet --force main
git reset --hard baseline
git clean -fd

echo "Deleting feature, release and Gearset promotion branches on GitHub"
for b in $(git ls-remote --heads origin | awk '{print $2}' | sed 's#^refs/heads/##' | grep -E '^(feature|release|gs-pipeline)/' || true); do
  echo "  - $b"
  git push --quiet origin --delete "$b" || true
done

echo "Setting main and uat on GitHub back to baseline"
git push --force --quiet origin "baseline^{commit}:refs/heads/main"
git push --force --quiet origin "baseline^{commit}:refs/heads/uat"
git branch -f uat baseline > /dev/null

echo "Deleting feature, release and promotion branches on this computer"
for b in $(git for-each-ref --format='%(refname:short)' refs/heads/feature refs/heads/release refs/heads/gs-pipeline); do
  echo "  - $b"
  git branch -D "$b" > /dev/null
done

echo "Closing pull requests that are still open"
for n in $(gh pr list --state open --json number --jq '.[].number' 2>/dev/null || true); do
  gh pr close "$n" --comment "Closed by reset before a new recorded run." > /dev/null 2>&1 || true
  echo "  - #$n"
done

git tag -d uat-known-good > /dev/null 2>&1 || true
git fetch origin --prune --quiet
git branch --set-upstream-to=origin/main main > /dev/null
git branch --set-upstream-to=origin/uat uat > /dev/null
echo "=== Git is back at baseline ==="
