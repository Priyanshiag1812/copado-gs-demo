#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# prepare-start.sh  -  build the exact starting state for one use case run
#                      (Gearset setup)
#
# Usage:   ./scripts/prepare-start.sh <pl1|bu1|te1|re1|re2|re3|re4|e2e>
# Example: ./scripts/prepare-start.sh te1
#
# 1. Resets Git (main, uat, all feature and Gearset promotion branches) and
#    all three orgs to baseline (not for pl1).
# 2. Builds what the use case needs, the way a team member would in the
#    Gearset pipeline, from the reference folder (default ~/copado-reference,
#    or set COPADO_REF). Where the start needs a change in uat, it promotes it
#    through a Gearset promotion branch and waits for Gearset's CI job to deploy.
# Takes 5 to 40 minutes. Run by a person only, before the recording starts.
# ---------------------------------------------------------------------------
set -e

UC="$1"
case "$UC" in
  pl1|bu1|te1|re1|re2|re3|re4|e2e) ;;
  *) echo "Usage: ./scripts/prepare-start.sh <pl1|bu1|te1|re1|re2|re3|re4|e2e>"; exit 2 ;;
esac

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
REF="${COPADO_REF:-$HOME/copado-reference}"
D="force-app/main/default"
# shellcheck source=/dev/null
. "$ROOT/scripts/gs-helpers.sh"

if [ ! -f "$REF/demo1/layouts/Account-Account Layout.layout-meta.xml" ]; then
  echo "Reference folder not ready at $REF. Finish setup Part 12 first."
  exit 2
fi

copy_ref()    { cp -R "$REF/$1/." "$D/"; }
deploy_to()   { echo "    Deploying to $1"; sf_deploy --source-dir force-app --target-org "$1" --wait 30; }
# Edit a file in place. Works with both Mac (BSD) and Windows Git Bash (GNU) sed.
replace_in()  { sed "$1" "$2" > "$2.tmp" && mv "$2.tmp" "$2"; }

MAIN_BRANCH="feature/$MAIN_STORY-account-health"
TEAM_BRANCH="feature/$TEAMMATE_STORY-health-notes"
BAD_BRANCH="feature/$BAD_STORY-stronger-penalty"
RC_BRANCH="release/$MAIN_STORY-rc"

echo "################ Preparing start state for: $UC ################"
if [ "$UC" = "pl1" ]; then
  echo "PL1 needs no Git or org preparation. Prepare Jira only (see the guide, PL1 'Before you start')."
  echo "################ Start state for pl1 is ready ################"
  exit 0
fi

./scripts/reset-git.sh
for org in dev uat prod; do ./scripts/reset-org.sh "$org"; done
git checkout --quiet main

case "$UC" in
  bu1|e2e)
    echo "Start state: Git and all orgs at baseline."
    ;;

  te1)
    gs_feature "$MAIN_BRANCH" main
    copy_ref demo1
    gs_commit "$MAIN_STORY: Account Health Score (code only, tests not written yet)"
    deploy_to dev
    ;;

  re1)
    gs_feature "$MAIN_BRANCH" main
    copy_ref demo1
    copy_ref demo1-tests
    gs_commit "$MAIN_STORY: Account Health Score with Apex tests"
    deploy_to dev
    ;;

  re2)
    gs_feature "$RC_BRANCH" main
    copy_ref demo1
    copy_ref demo1-tests
    copy_ref re2-planted
    gs_commit "$MAIN_STORY: release candidate for uat"
    gs_open_pr "$RC_BRANCH" uat "$MAIN_STORY release candidate for uat"
    echo "    Gearset now validates this pull request (it can take 10 minutes)."
    ;;

  re3)
    echo "== 1. The teammate's story is built and promoted to uat =="
    gs_feature "$TEAM_BRANCH" main
    copy_ref demo2
    gs_commit "$TEAMMATE_STORY: Health Notes field on Account"
    gs_promote "$TEAM_BRANCH" uat "$TEAMMATE_STORY Health Notes field on Account"
    gs_wait_field uat Health_Notes__c
    echo "== 2. The main story, branched from main before that, is built and tested =="
    git checkout --quiet main
    gs_feature "$MAIN_BRANCH" main
    copy_ref demo1
    copy_ref demo1-tests
    gs_commit "$MAIN_STORY: Account Health Score with Apex tests"
    deploy_to dev
    ;;

  re4)
    echo "== 1. A good release: the main story is promoted to uat and checked =="
    gs_feature "$MAIN_BRANCH" main
    copy_ref demo1
    copy_ref demo1-tests
    gs_commit "$MAIN_STORY: Account Health Score with Apex tests"
    gs_promote "$MAIN_BRANCH" uat "$MAIN_STORY Account Health Score on Account"
    gs_wait_class uat "POINTS_PER_OPEN_CASE = 10"
    ./scripts/release-check.sh uat
    git fetch --quiet origin uat
    git tag -f uat-known-good origin/uat > /dev/null
    echo "== 2. A bad release: the bad story changes the scoring rule and adds a field =="
    # Built on top of the main story's branch, because it changes the main story's class.
    git checkout --quiet -B "$BAD_BRANCH" "origin/$MAIN_BRANCH"
    replace_in 's/POINTS_PER_OPEN_CASE = 10;/POINTS_PER_OPEN_CASE = 15;/' "$D/classes/AccountHealthService.cls"
    replace_in 's/Assert.areEqual(50, /Assert.areEqual(35, /' "$D/classes/AccountHealthServiceTest.cls"
    replace_in 's/Assert.areEqual(90, /Assert.areEqual(85, /' "$D/classes/AccountHealthServiceTest.cls"
    copy_ref demo3
    gs_commit "$BAD_STORY: change open-case penalty to 15 and add Health Trend field"
    gs_promote "$BAD_BRANCH" uat "$BAD_STORY Stronger open-case penalty and Health Trend field"
    gs_wait_class uat "POINTS_PER_OPEN_CASE = 15"
    echo ""
    echo ">>> Now checking uat after the $BAD_STORY release. This check is EXPECTED TO FAIL. <<<"
    ./scripts/release-check.sh uat || true
    ;;
esac

case "$UC" in
  bu1|e2e) git checkout --quiet main ;;
  te1|re1|re3) git checkout --quiet "$MAIN_BRANCH" ;;
  re2) git checkout --quiet "$RC_BRANCH" ;;
  re4) git fetch --quiet origin uat; git checkout --quiet uat; git reset --quiet --hard origin/uat ;;
esac

echo ""
echo "################ Start state for $UC is ready ################"
echo "Current branch: $(git rev-parse --abbrev-ref HEAD)"
