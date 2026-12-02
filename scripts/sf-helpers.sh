#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# sf-helpers.sh  -  shared helpers for the other scripts (not run on its own)
#
# On some Windows setups the Salesforce CLI returns a non-zero exit code even
# when a command succeeded. So these helpers never trust the exit code: they
# run sf with --json and read the real result. Every command here ends in
# "|| true" so that "set -e" in the calling script never stops on a fake error.
# ---------------------------------------------------------------------------

# sf_deploy <arguments for "sf project deploy start">
# Prints a short summary. Returns 0 only if the deploy really succeeded.
sf_deploy() {
  local out st ce te
  out="$(mktemp)"
  sf project deploy start "$@" --json > "$out" 2>/dev/null || true
  st="$(jq -r '.result.status // "unknown"' "$out" 2>/dev/null || true)"
  ce="$(jq -r '.result.numberComponentErrors // 0' "$out" 2>/dev/null || true)"
  te="$(jq -r '.result.numberTestErrors // 0' "$out" 2>/dev/null || true)"
  echo "    Deploy status: $st  (component errors: $ce, test failures: $te)"
  jq -r '.result.details.componentFailures // [] | if type == "array" then . else [.] end | .[] | "    Component error: \(.fullName): \(.problem)"' "$out" 2>/dev/null || true
  jq -r '.result.details.runTestResult.failures // [] | if type == "array" then . else [.] end | .[] | "    Test failure: \(.name).\(.methodName): \(.message)"' "$out" 2>/dev/null || true
  jq -r 'select(.status != 0 and .message != null) | "    Message: \(.message)"' "$out" 2>/dev/null || true
  rm -f "$out"
  if [ "$st" = "Succeeded" ] && [ "$ce" = "0" ] && [ "$te" = "0" ]; then
    return 0
  fi
  return 1
}

# sf_json <file> <arguments for sf>
# Runs "sf <arguments> --json" and saves the JSON in <file>.
# Returns 0 only if the JSON says status 0 (success).
sf_json() {
  local file="$1"; shift
  sf "$@" --json > "$file" 2>/dev/null || true
  [ "$(jq -r '.status // 1' "$file" 2>/dev/null || echo 1)" = "0" ]
}

# sf_err <file>: prints the error message from a saved sf JSON result.
sf_err() {
  jq -r '.message // .result.error // .result.message // "no message"' "$1" 2>/dev/null || echo "no message"
}
