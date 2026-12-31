#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests .github/scripts/is-testing.sh.
# Run: .github/scripts/tests/is-testing.test.sh
set -euo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../is-testing.sh"
fail=0

# check <tag> <existing tags, space separated> <expected>
check() {
  local got
  got="$(tr ' ' '\n' <<<"$2" | "$script" "$1")"
  if [[ "$got" != "$3" ]]; then
    echo "FAIL: $1 with [$2]: got $got, want $3"
    fail=1
  fi
}

check v9.3.9-rc.2   "v9.3.8 v9.3.9-rc.1 v9.3.9-rc.2"       true
check v9.3.9        "v9.3.9-rc.1 v9.3.9-rc.2 v9.3.9"       true
check v9.3.9-rc.2   "v9.3.9-rc.2 v9.3.9"                   false
check v9.3.9-rc.10  "v9.3.9-rc.2 v9.3.9-rc.10"             true
check v9.3.9-rc.2   "v9.3.9-rc.2 v9.3.9-rc.10"             false
check v9.4.0-rc.1   "v9.3.9 v9.3.10 v9.4.0-rc.1"           true
check v9.3.10       "v9.3.9 v9.4.0-rc.1 v9.3.10"           false
check v9.3.9-1      "v9.3.9 v9.3.9-1"                      true
check v9.3.9-rc.1   "v9.3.8"                               true
check v9.3.10       "v9.3.9 v9.3.10 v9.3.10-hotfix.1"      true
check v9.3.10-hotfix.1 "v9.3.9 v9.3.10-hotfix.1"           false
check v9.3.9        ""                                     true

# release.yml pipes `gh api` into the script, which is still waiting on the
# network when a hotfix prerelease is decided: the writer must not get SIGPIPE.
got="$({ sleep 1; echo v9.3.9; } | "$script" v9.3.10-hotfix.1)" || got="exit $?"
if [[ "$got" != false ]]; then
  echo "FAIL: v9.3.10-hotfix.1 from a slow writer: got $got, want false"
  fail=1
fi

[[ $fail -eq 0 ]] && echo "is-testing: all tests passed"
exit "$fail"
