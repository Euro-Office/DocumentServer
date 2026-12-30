#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Reads on stdin a JSON array of the stable build's CI runs of one commit,
# each with its artifacts, and prints what to do with that commit:
#   skip    a run is still going, or an attempt of the last 6 days left packages of
#           both arches that are kept for more than two days
#   failed  the last run, less than 6 days old, ended without packages: building it again won't help
#   build   anything else: never built, cancelled, or the last run is old (GitHub drops
#           expired artifacts from the list, so its packages may be gone)
set -euo pipefail

jq -r '
  # a re-run keeps created_at, and its artifacts are kept from their own upload
  def started: .run_started_at // .created_at;
  def recent: (started | fromdateiso8601) > now - 6 * 86400;
  def packaged($left): [.artifacts[] | select((.expired | not) and (.expires_at | fromdateiso8601) > now + $left) | .name]
    | contains(["packages-amd64", "packages-arm64"]);
  if any(.[]; .status != "completed" or (recent and packaged(2 * 86400))) then "skip"
  elif (sort_by(started) | last) as $last | $last != null and ($last | recent and .conclusion != "cancelled" and (packaged(0) | not)) then "failed"
  else "build" end'
