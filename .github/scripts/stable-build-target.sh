#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Reads `git ls-remote` output on stdin and prints "<branch> <sha>" of the
# newest stable-X.Y branch, or nothing when its tip is a vX.Y.* tag (the
# release build has those packages already). Patch branches like
# stable-9.3.7 are not stable branches.
# Usage: git ls-remote URL 'refs/heads/stable-*' 'refs/tags/v*' | stable-build-target.sh
set -euo pipefail

refs=$(cat)
branch=$(sed -nE 's#^[0-9a-f]+\trefs/heads/(stable-[0-9]+\.[0-9]+)$#\1#p' <<<"$refs" | sort -V | tail -n 1)
[[ -n "$branch" ]] || exit 0
tip=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1 }' <<<"$refs")
series="refs/tags/v${branch#stable-}."
# Lightweight tags and the peeled ^{} line of annotated tags name the commit.
if awk -v tip="$tip" -v series="$series" '$1 == tip && index($2, series) == 1 { found = 1 } END { exit !found }' <<<"$refs"; then
  exit 0
fi
echo "$branch $tip"
