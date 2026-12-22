#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Reads on stdin a JSON array of the stable build's CI runs of one commit,
# each with its artifacts, and prints what to do with that commit:
#   skip    a run is still going, or packages of both arches are less than 6 days old
#   failed  the last run, less than 6 days old, ended without packages: building it again won't help
#   build   anything else: never built, cancelled, or the last run is old (GitHub drops
#           expired artifacts from the list, so its packages may be gone)
set -euo pipefail

jq -r '
  def recent: (.created_at | fromdateiso8601) > now - 6 * 86400;
  def packaged: [.artifacts[] | select(.expired | not) | .name] | contains(["packages-amd64", "packages-arm64"]);
  if any(.[]; .status != "completed" or (recent and packaged)) then "skip"
  elif (sort_by(.created_at) | last) as $last | $last != null and ($last | recent and .conclusion != "cancelled" and (packaged | not)) then "failed"
  else "build" end'
