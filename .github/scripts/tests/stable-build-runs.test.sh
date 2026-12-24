#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests that stable-build-runs.sh never drops a run it could not read.
# Run: .github/scripts/tests/stable-build-runs.test.sh
set -euo pipefail

runs="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/stable-build-runs.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail=0

# fake gh: two runs, and the artifacts call of run $BROKEN fails
cat > "$tmp/gh" <<'GH'
#!/usr/bin/env bash
case $2 in
  *"/runs/${BROKEN:-none}/artifacts"*) exit 1 ;;
  */artifacts*) echo '{"artifacts":[{"name":"packages-amd64"}]}' ;;
  *) [[ "${BROKEN:-}" != list ]] || exit 1
     printf '%s\n' '{"id":1}' '{"id":2}' ;;
esac
GH
chmod +x "$tmp/gh"
export PATH="$tmp:$PATH" GITHUB_REPOSITORY=o/r

got=$("$runs" stable-9.3 abc | jq -c '[.[] | [.id, .artifacts[].name]]')
want='[[1,"packages-amd64"],[2,"packages-amd64"]]'
[[ "$got" == "$want" ]] || { echo "FAIL: lists runs with artifacts (got '$got', expected '$want')"; fail=1; }

for broken in list 1 2; do
  if BROKEN=$broken "$runs" stable-9.3 abc >/dev/null 2>&1; then
    echo "FAIL: a failed call ($broken) is not reported"
    fail=1
  fi
done

[[ $fail == 0 ]] && echo "stable-build-runs tests passed"
exit "$fail"
