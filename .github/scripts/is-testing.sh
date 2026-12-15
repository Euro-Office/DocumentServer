#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Prints true if <tag> is the highest release among the tags on stdin,
# counting release candidates (v9.4.0-rc.1) as well as stable releases
# (vX.Y.Z, vX.Y.Z-N), otherwise false. Only that release moves :testing,
# which is :latest plus the release candidates; other prereleases
# (v9.3.10-hotfix.1) never do.
# Usage: git tag -l 'v*' | is-testing.sh <tag>
set -euo pipefail

tag="$1"
release='^v[0-9]+\.[0-9]+\.[0-9]+((-[1-9][0-9]*)|(-rc\.[1-9][0-9]*))?$'

if [[ ! "$tag" =~ $release ]]; then
  # Read stdin anyway: exiting while the writer is still busy kills it with
  # SIGPIPE, which fails the caller's pipefail pipeline.
  cat >/dev/null
  echo false
  exit 0
fi

# sort -V puts v9.4.0-rc.1 after v9.4.0; with ~, as in apt and dnf, the
# release candidate sorts before its release.
highest="$({ grep -E "$release" || true; echo "$tag"; } | sed 's/-rc\./~rc./' | sort -V | tail -n 1)"
if [[ "$highest" == "${tag/-rc./~rc.}" ]]; then echo true; else echo false; fi
