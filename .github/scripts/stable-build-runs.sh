#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# stable-build-runs.sh <branch> <sha>
#
# Prints a JSON array of the stable build's ci.yml runs of that commit, each
# with its artifacts. Fails when any API call fails: a run left out would be
# decided about as if it never happened.
set -euo pipefail

# a person's manual run may use other submodule branches: only this workflow's runs count
runs=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ci.yml/runs?branch=$1&head_sha=$2&event=workflow_dispatch&per_page=20" \
  --jq '.workflow_runs[] | select(.actor.login == "github-actions[bot]") | {id, status, conclusion, created_at, run_started_at}')

while read -r run; do
  [[ -n "$run" ]] || continue
  gh api "repos/$GITHUB_REPOSITORY/actions/runs/$(jq .id <<<"$run")/artifacts?per_page=100" |
    jq --argjson run "$run" '$run + {artifacts}'
done <<<"$runs" | jq -s .
