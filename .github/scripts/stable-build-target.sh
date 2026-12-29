#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Reads `git ls-remote` output on stdin and prints "<branch> <sha>" of the
# stable-X.Y branch of the newest release's line (Euro-Office/smoke looks
# there too), or nothing when its tip is a final release tag (vX.Y.Z or
# vX.Y.Z-N, the release build has those packages already). Release
# candidates are built here. Patch branches like stable-9.3.7 don't count.
# Usage: git ls-remote URL 'refs/heads/stable-*' 'refs/tags/v*' | stable-build-target.sh
set -euo pipefail

refs=$(cat)
# Lightweight tags and the peeled ^{} line of annotated tags name the commit.
final='refs/tags/v[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?(\^\{\})?$'
line=$(sed -nE 's#^[0-9a-f]+\trefs/tags/v([0-9]+\.[0-9]+)\.[0-9]+(-[0-9]+)?(\^\{\})?$#\1#p' <<<"$refs" | sort -V | tail -n 1)
[[ -n "$line" ]] || exit 0
branch="stable-$line"
tip=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1 }' <<<"$refs")
[[ -n "$tip" ]] || exit 0
if grep -qE "^$tip"$'\t'"$final" <<<"$refs"; then
  exit 0
fi
echo "$branch $tip"
