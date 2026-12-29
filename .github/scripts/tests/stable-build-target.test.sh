#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests which branch and commit stable-build-target.sh picks from ls-remote output.
# Run: .github/scripts/tests/stable-build-target.test.sh
set -euo pipefail

pick="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/stable-build-target.sh"
a=1111111111111111111111111111111111111111
b=2222222222222222222222222222222222222222
c=3333333333333333333333333333333333333333
fail=0

expect() {
  local want="$1" name="$2" refs="$3" got
  got=$(printf '%b' "$refs" | "$pick")
  [[ "$got" == "$want" ]] || { echo "FAIL: $name (got '$got', expected '$want')"; fail=1; }
}

expect "stable-9.3 $a" "backports after the release" "$a\trefs/heads/stable-9.3\n$b\trefs/tags/v9.3.10\n"
expect "" "tip is the release (lightweight tag)" "$a\trefs/heads/stable-9.3\n$a\trefs/tags/v9.3.10\n"
expect "" "tip is the release (annotated tag)" "$a\trefs/heads/stable-9.3\n$c\trefs/tags/v9.3.10\n$a\trefs/tags/v9.3.10^{}\n"
expect "" "tip is a respin of the release" "$a\trefs/heads/stable-9.3\n$a\trefs/tags/v9.3.10-1\n"
expect "stable-9.3 $a" "release candidates are built" "$a\trefs/heads/stable-9.3\n$a\trefs/tags/v9.3.11-rc.1\n$b\trefs/tags/v9.3.10\n"
expect "stable-9.3 $a" "a new branch waits for its first release" "$a\trefs/heads/stable-9.3\n$b\trefs/heads/stable-10.0\n$c\trefs/tags/v9.3.10\n$b\trefs/tags/v10.0.0-rc.1\n"
expect "stable-10.0 $b" "newest release line" "$a\trefs/heads/stable-9.3\n$b\trefs/heads/stable-10.0\n$c\trefs/tags/v9.3.10\n$c\trefs/tags/v10.0.0\n"
expect "stable-9.3 $a" "patch branches are ignored" "$a\trefs/heads/stable-9.3\n$b\trefs/heads/stable-9.3.8\n$c\trefs/tags/v9.3.10\n"
expect "" "no release yet" "$a\trefs/heads/stable-9.3\n"
expect "" "no stable branch" "$a\trefs/tags/v9.3.10\n"

[[ $fail == 0 ]] && echo "stable-build-target tests passed"
exit "$fail"
