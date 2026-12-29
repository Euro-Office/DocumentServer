#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Tests build/scripts/lib/fonts-fingerprint.sh: every input of
# documentserver-generate-allfonts.sh must change the fingerprint.
# Run: .github/scripts/tests/fonts-fingerprint.test.sh
#
# The sh -c snippet is meant to stay unexpanded.
# shellcheck disable=SC2016
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lib="$here/../../../build/scripts/lib/fonts-fingerprint.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail=0
for sh in dash bash; do
  command -v "$sh" >/dev/null || continue
  www="$tmp/$sh"
  mkdir -p "$www/documentserver/core-fonts" "$www/Data/custom-fonts" "$www/elsewhere"
  echo a > "$www/elsewhere/linked.ttf"

  fp() { DATA_DIR="$www/elsewhere" "$sh" -c '. "$1"; fonts_fingerprint "$2"' sh "$lib" "$www/documentserver"; }
  last="$(fp)"
  changed() {
    local now
    now="$(fp)"
    [[ "$now" != "$last" ]] || { echo "FAIL ($sh): $1 not noticed"; fail=1; }
    last="$now"
  }

  echo a > "$www/documentserver/core-fonts/core.ttf"
  changed "font in core-fonts"
  echo a > "$www/Data/custom-fonts/custom.ttf"
  changed "font in ../Data/custom-fonts with DATA_DIR elsewhere"
  ln -s "$www/elsewhere/linked.ttf" "$www/Data/custom-fonts/linked.ttf"
  changed "symlinked font"
  echo bb > "$www/elsewhere/linked.ttf"
  changed "new target of a symlinked font"
  echo "Garamond = EB Garamond" > "$www/Data/font-replacements.txt"
  changed "font-replacements.txt added"
  rm "$www/Data/font-replacements.txt"
  changed "font-replacements.txt removed"
  chmod 600 "$www/Data/custom-fonts/custom.ttf"
  changed "permissions of a font"
  mkdir "$www/extra"
  echo a > "$www/extra/extra.ttf"
  export CUSTOM_FONTS_PATH="$www/extra"
  changed "font in CUSTOM_FONTS_PATH"
  unset CUSTOM_FONTS_PATH
  last="$(fp)"
  touch -d @1000000000.1 "$www/Data/custom-fonts/custom.ttf"
  last="$(fp)"
  touch -d @1000000000.9 "$www/Data/custom-fonts/custom.ttf"
  [[ "$(fp)" == "$last" ]] || { echo "FAIL ($sh): depends on fractions of a second"; fail=1; }
done

[[ $fail -eq 0 ]] && echo "OK: fonts-fingerprint"
exit $fail
