#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests that develop/eo.sh starts instances with a small, configurable number
# of converter workers. docker is a stub that records the `docker run` call.
# Run: .github/scripts/tests/eo-sh-workers.test.sh
set -euo pipefail

eo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../../develop/eo.sh"
fail=0

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cat >"$tmp/docker" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  inspect) exit 1 ;;                       # no instance exists yet
  run) shift; printf '%s\n' "$@" >"$DOCKER_RUN_LOG" ;;
  port) echo 0.0.0.0:40000 ;;
esac
exit 0
EOF
chmod +x "$tmp/docker"
export PATH="$tmp:$PATH" DOCKER_RUN_LOG="$tmp/run.log"

# run [<EO_CONVERTER_WORKERS>]: prints the NODE_CONFIG passed to `docker run`,
# or "exit" when eo.sh refused to start.
run() {
  rm -f "$DOCKER_RUN_LOG"
  if [[ $# -gt 0 ]]; then
    EO_CONVERTER_WORKERS="$1" "$eo" up t >/dev/null 2>&1 || { echo exit; return; }
  else
    (unset EO_CONVERTER_WORKERS; "$eo" up t >/dev/null 2>&1) || { echo exit; return; }
  fi
  [[ -f "$DOCKER_RUN_LOG" ]] || { echo "no docker run"; return; }
  sed -n 's/^NODE_CONFIG=//p' "$DOCKER_RUN_LOG"
}

# check <label> <got> <want>
check() {
  if [[ "$2" != "$3" ]]; then
    echo "FAIL: $1: got [$2], want [$3]"
    fail=1
  fi
}

workers() { printf '{"FileConverter":{"converter":{"workercount":%s}}}' "$1"; }

check "default"  "$(run)"    "$(workers 2)"
check "empty"    "$(run '')" "$(workers 2)"
check "6"        "$(run 6)"  "$(workers 6)"
check "32"       "$(run 32)" "$(workers 32)"
for bad in 0 -1 1.5 two 2x ' 2' '2}'; do
  check "invalid [$bad]" "$(run "$bad")" exit
done

[[ $fail -eq 0 ]] && echo "eo-sh-workers: all tests passed"
exit "$fail"
