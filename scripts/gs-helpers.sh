#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# gs-helpers.sh  -  shared Gearset-pipeline helpers (sourced, not run on its own)
#
# Used by prepare-start.sh and the trial tools. They build start states the way
# a team member does in a Gearset pipeline: a feature branch from main, a
# promotion branch "gs-pipeline/<feature>_-_<environment branch>" (Gearset's
# documented naming), a pull request, a merge. Gearset's CI job for that
# environment then deploys to the org, and these helpers wait until the org
# really has the change. Queries go in a file (--file): on Windows, sf runs
# through the command prompt, which breaks on = and % in a typed query.
# ---------------------------------------------------------------------------

GS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "$GS_ROOT/scripts/sf-helpers.sh"
# shellcheck source=/dev/null
. "$GS_ROOT/scripts/gs-settings.env"
# shellcheck source=/dev/null
. "$GS_ROOT/scripts/story-keys.env"

# gs_q <org> "<SOQL>"  ->  prints the records as a JSON array ("[]" if none or on error)
gs_q() {
  local d; d="$(mktemp -d)"
  printf "%s" "$2" > "$d/q.soql"
  sf data query --target-org "$1" --file "$d/q.soql" --json > "$d/out.json" 2>/dev/null || true
  jq -c '.result.records // []' "$d/out.json" 2>/dev/null || echo '[]'
  rm -rf "$d"
}

# gs_feature <branch> <base>: new branch from origin/<base>, checked out
gs_feature() {
  git fetch --quiet origin "$2"
  git checkout --quiet -B "$1" "origin/$2"
  echo "    Branch $1 created from $2"
}

# gs_commit "<message>": commit force-app and push the current branch
gs_commit() {
  git add -A force-app
  git commit --quiet -m "$1"
  git push --quiet -u origin HEAD
  echo "    Committed and pushed: $1"
}

# gs_open_pr <feature branch> <uat|main> "<title>"
# Opens a pull request from the feature branch into the environment branch, as a
# developer would. Gearset turns it into its own promotion pull request.
gs_open_pr() {
  local url
  url="$(gh pr create --base "$2" --head "$1" --title "$3" \
        --body "Jira: ${JIRA_SITE%/}/browse/${3%% *}" 2>&1 | tail -n 1)"
  echo "    Pull request opened: $url"
}

# gs_promote <feature branch> <uat|main> "<title>"
# Promotes a feature into an environment branch through a Gearset promotion
# branch and merges it. Used only to BUILD start states (never during a run).
gs_promote() {
  local feature="$1" env="$2" promo="gs-pipeline/$1_-_$2" pr
  git fetch --quiet origin "$feature"
  git push --quiet --force origin "origin/$feature:refs/heads/$promo"
  pr="$(gh pr list --head "$promo" --base "$env" --state open --json number --jq '.[0].number' 2>/dev/null)"
  if [ -z "$pr" ]; then
    gh pr create --base "$env" --head "$promo" --title "$3" \
      --body "Jira: ${JIRA_SITE%/}/browse/${3%% *}" > /dev/null 2>&1 || true
    sleep 5
    pr="$(gh pr list --head "$promo" --base "$env" --state open --json number --jq '.[0].number' 2>/dev/null)"
  fi
  if [ -z "$pr" ]; then
    echo "ERROR: could not open the promotion pull request $promo -> $env."
    return 1
  fi
  if ! gh pr merge "$pr" --merge > /dev/null 2>&1; then
    echo "ERROR: could not merge pull request #$pr ($promo -> $env). Is there a conflict?"
    return 1
  fi
  echo "    Promoted $feature into $env (pull request #$pr merged)"
}

# gs_wait_class <org> "<text>": waits until AccountHealthService in <org> contains <text>
gs_wait_class() {
  local i n=$(( ${GS_DEPLOY_WAIT_MIN:-25} * 4 ))
  echo "    Waiting for Gearset's CI job to deploy to $1 (up to ${GS_DEPLOY_WAIT_MIN:-25} minutes)"
  for i in $(seq 1 "$n"); do
    if gs_q "$1" "SELECT Body FROM ApexClass WHERE Name = 'AccountHealthService'" | jq -e --arg t "$2" '.[0].Body // "" | contains($t)' > /dev/null 2>&1; then
      echo "    $1 has the change"
      return 0
    fi
    sleep 15
  done
  echo "ERROR: Gearset did not deploy to $1 in time. Open Gearset > Pipelines > the environment > CI job history."
  return 1
}

# gs_wait_field <org> <field API name on Account>: waits until the field exists in <org>
gs_wait_field() {
  local i n=$(( ${GS_DEPLOY_WAIT_MIN:-25} * 4 ))
  echo "    Waiting for Gearset's CI job to deploy $2 to $1 (up to ${GS_DEPLOY_WAIT_MIN:-25} minutes)"
  for i in $(seq 1 "$n"); do
    if [ "$(gs_q "$1" "SELECT QualifiedApiName FROM FieldDefinition WHERE EntityDefinition.QualifiedApiName = 'Account' AND QualifiedApiName = '$2'" | jq 'length')" != "0" ]; then
      echo "    $1 has $2"
      return 0
    fi
    sleep 15
  done
  echo "ERROR: Gearset did not deploy $2 to $1 in time. Open Gearset > Pipelines > the environment > CI job history."
  return 1
}
