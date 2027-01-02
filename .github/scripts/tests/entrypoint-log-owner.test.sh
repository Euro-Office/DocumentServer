#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests the log folder and ownership steps of the standalone entrypoint: after
# them, $EO_LOG and everything in it belongs to root, links and other special
# files in it are gone (their targets untouched), every program has its log
# folder, and $DATA_DIR, $EO_LIB and the ds-owned web assets still belong to ds.
# Runs once with a plain and once with a linked $EO_LOG. It needs root and a ds
# account, so it runs itself in a disposable container.
# Run: .github/scripts/tests/entrypoint-log-owner.test.sh
#
# The sh -c snippet is meant to stay unexpanded.
# shellcheck disable=SC2016
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../../.." && pwd)"

if [[ ! -f /.dockerenv || $(id -u) != 0 ]]; then
  exec docker run --rm --network none -v "$root:/src:ro" ubuntu:24.04 \
    bash /src/.github/scripts/tests/entrypoint-log-owner.test.sh
fi

id ds >/dev/null 2>&1 || useradd -r ds
entrypoint="$root/build/scripts/standalone/entrypoint.sh"
fail=0
check() { [[ -z "$2" ]] || { echo "FAIL ($label): $1:"; echo "$2"; fail=1; }; }

# The log folder is cleaned up before the first file in it is opened.
label=order
line() { grep -n -m1 -e "$1" "$entrypoint" | cut -d: -f1; }
own="$(line '^root_own_log_dirs$')" dirs="$(line '^ensure_log_dirs ')" touch="$(line 'touch "${EO_LOG}/nginx.access.log"')"
[[ -n $own && -n $dirs && -n $touch && $own -lt $dirs && $dirs -lt $touch ]] \
  || check "root_own_log_dirs, ensure_log_dirs, nginx.access.log" "lines ${own:-none} ${dirs:-none} ${touch:-none}"

log_step="$(grep -E '^(root_own_log_dirs$|ensure_log_dirs )' "$entrypoint")"
owner_step="$(sed -n '/^ensure_owner() {/,/^ensure_owner ds /p' "$entrypoint")"

run() {
  label=$1
  tmp="$(mktemp -d)"
  log="$tmp/log" data="$tmp/data" lib="$tmp/lib" outside="$tmp/outside"
  eo_root="$tmp/eo-root"
  if [[ $label == linked ]]; then
    mkdir -p "$tmp/disk"
    ln -s "$tmp/disk" "$log"
  fi
  mkdir -p "$log/docservice" "$data" "$lib" "$outside"
  mkdir -p "$eo_root/web-apps/apps/api/documents" "$eo_root/sdkjs/common" \
    "$eo_root/fonts" "$eo_root/sdkjs-plugins"
  touch "$eo_root/web-apps/apps/api/documents/api.js" "$eo_root/sdkjs/common/AllFonts.js" \
    "$eo_root/fonts/font_selection.bin" "$eo_root/sdkjs-plugins/plugin.js"
  echo keep >"$outside/target"
  touch "$log/docservice/err.log" "$log/ds-example_out.log"
  chmod 666 "$log/ds-example_out.log"
  ln -s "$outside/target" "$log/docservice/out.log"
  ln -s "$outside/missing" "$log/converter"
  ln "$outside/target" "$log/nginx.error.log"
  mkfifo "$log/nginx.access.log"
  chown -R ds:ds "$log/" "$data" "$lib" "$outside"

  EO_LOG="$log" DATA_DIR="$data" EO_LIB="$lib" EO_ROOT="$eo_root" DB_HOST=db AMQP_HOST=mq \
    SUPERVISOR_CONF_DIR="$root/build/configs/standalone/supervisor" \
    sh -ec '. "$1"; eval "$2"; eval "$3"' sh "$root/build/scripts/lib/log-dirs.sh" "$log_step" "$owner_step" \
    || check "the steps failed" "exit $?"

  check "not owned by root:root" "$(find -H "$log" \( ! -user 0 -o ! -group 0 \) -print)"
  check "writable by group or others" "$(find -H "$log" -perm /022 -print)"
  check "links or special files left" "$(find -H "$log" -mindepth 1 ! -type f ! -type d -print)"
  check "hard link left" "$(find -H "$log" -type f -links +1 -print)"
  check "link target changed" "$(stat -c '%U %h' "$outside/target" | grep -vx 'ds 1'; grep -vx keep "$outside/target"; ls "$outside/missing" 2>/dev/null)"
  for dir in adminpanel converter docservice metrics; do
    [[ -d "$log/$dir" && ! -L "$log/$dir" ]] || check "log folder missing" "$dir"
  done
  check "data folders not owned by ds" "$(find "$data" "$lib" ! -user ds -print)"
  check "web assets not owned by ds" "$(find "$eo_root" -mindepth 1 \( ! -user ds -o ! -group ds \) -print)"
  rm -rf "$tmp"
}

run plain
run linked

[[ $fail -eq 0 ]] && echo "OK: entrypoint-log-owner"
exit $fail
