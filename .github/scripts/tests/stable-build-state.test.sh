#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests whether stable-build-state.sh builds a commit again.
# Run: .github/scripts/tests/stable-build-state.test.sh
set -euo pipefail

state="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/stable-build-state.sh"
fail=0

# run <days old> <status> <conclusion> <expired> <artifact name>...
# STARTED=<days ago> is the last attempt of a re-run, UPLOADED the age of its artifacts
run() {
  local days=$1 status=$2 conclusion=$3 expired=$4
  shift 4
  local started=${STARTED:-$days}
  jq -n --argjson days "$days" --argjson started "$started" --argjson uploaded "${UPLOADED:-$started}" --argjson expired "$expired" --arg status "$status" --arg conclusion "$conclusion" \
    'def ago($d): now - $d * 86400 | floor | todate;
    {status: $status, conclusion: $conclusion, created_at: ago($days), run_started_at: ago($started),
      artifacts: [$ARGS.positional[] | {name: ., expired: $expired, expires_at: ago($uploaded - 7)}]}' --args "$@"
}

expect() {
  local want="$1" name="$2" got
  shift 2
  got=$(printf '%s\n' "$@" | jq -s 'map(select(. != null))' | "$state")
  [[ "$got" == "$want" ]] || { echo "FAIL: $name (got '$got', expected '$want')"; fail=1; }
}

both=(packages-amd64 packages-arm64)
expect build "never built" null
expect skip "still building" "$(run 0 in_progress "" false)"
expect skip "built" "$(run 1 completed success false "${both[@]}")"
expect skip "a red test leg, packages there" "$(run 1 completed failure false "${both[@]}")"
expect build "less than two days left, before the next run could come too late" "$(run 5.5 completed success false "${both[@]}")"
expect build "packages about to expire" "$(run 6.5 completed success false "${both[@]}")"
expect build "expired packages" "$(run 8 completed success true "${both[@]}")"
expect build "an old run, its artifacts gone from the list" "$(run 8 completed failure false)"
expect failed "the build failed" "$(run 1 completed failure false)"
expect failed "one arch failed" "$(run 1 completed failure false packages-amd64)"
expect build "cancelled" "$(run 1 completed cancelled false)"
expect failed "a failed re-run of an old run" "$(STARTED=5 run 9 completed failure false)"
expect skip "a re-run that made packages" "$(STARTED=1 run 9 completed success false "${both[@]}")"
expect skip "a re-run of the tests only" "$(STARTED=1 UPLOADED=3 run 3 completed success false "${both[@]}")"
expect build "a new re-run holding only old packages" "$(STARTED=0 UPLOADED=6.5 run 7 completed success false "${both[@]}")"
expect failed "the newest run counts" "$(run 9 completed success true "${both[@]}")" "$(run 1 completed failure false)"

[[ $fail == 0 ]] && echo "stable-build-state tests passed"
exit "$fail"
