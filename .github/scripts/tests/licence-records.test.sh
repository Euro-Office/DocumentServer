#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
#
# Checks that the package build gets the submodules' MODIFICATIONS.txt
# (combined by document-server-package) and the image ships the result.
# Run: .github/scripts/tests/licence-records.test.sh
set -euo pipefail

docker="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../build/.docker" && pwd)"
fail=0

need() {
  grep -Eq "$2" "$docker/$1" || { echo "FAIL: $1 lacks /$2/"; fail=1; }
}

repos='core sdkjs web-apps server sdkjs-forms'
# The parts document-server-package combines, when its submodule is checked out.
makefile=${PACKAGE_MAKEFILE:-$docker/../../document-server-package/Makefile}
if [[ -f $makefile ]]; then
  # shellcheck disable=SC2016 # a literal Makefile line
  parts=$(sed -n 's/^MODIFICATIONS_PARTS ?= $(foreach repo,\([^,]*\),.*/\1/p' "$makefile")
  [[ $parts == "$repos" ]] || { echo "FAIL: $makefile combines '$parts', the Dockerfile copies '$repos'"; fail=1; }
  # This repository's own part, from SOURCE_ROOT itself
  # shellcheck disable=SC2016 # a literal Makefile line
  grep -q '^MODIFICATIONS_PARTS ?= .* $(SOURCE_ROOT)/MODIFICATIONS.txt ' "$makefile" \
    || { echo "FAIL: $makefile does not combine this repository's MODIFICATIONS.txt"; fail=1; }
else
  echo "skip: no $makefile, not comparing with its parts"
fi

for repo in $repos; do
  need packages.bake.Dockerfile "^ *COPY $repo/MODIFICATIONS.txt +/src/$repo/\$"
done
need packages.bake.Dockerfile '^ *COPY MODIFICATIONS.txt +/src/$'
# Every build regenerates the full record of every combined part
records=$(sed -n 's/^ *submodules: \(\. \)/\1/p' "$docker/../../.github/workflows/build.yml")
[[ $records == ". $repos document-server-package" ]] \
  || { echo "FAIL: build.yml writes records for '$records', the package combines '. $repos document-server-package'"; fail=1; }
[[ -f $docker/../../MODIFICATIONS.txt ]] || { echo "FAIL: no MODIFICATIONS.txt in this repository"; fail=1; }
need packages.bake.Dockerfile '^ *SOURCE_ROOT=/src$'
# NOTICE names the commits of the build (document-server-package's BUILD_COMMITS)
need ../docker-bake.hcl '^ *BUILD_COMMITS += "\$\{BUILD_COMMITS\}"$'
need packages.bake.Dockerfile '^ *ARG BUILD_COMMITS$'
need packages.bake.Dockerfile '^ *BUILD_COMMITS="\$\{BUILD_COMMITS\}" \\$'
# Third-party lists and texts document-server-package appends to 3rd-Party.txt and license/<repo>/
for repo in core web-apps sdkjs; do
  need packages.bake.Dockerfile "^ *COPY $repo/3DPARTY.md +/src/$repo/\$"
  need packages.bake.Dockerfile "^ *COPY $repo/LICENSES/ +/src/$repo/LICENSES/\$"
  if [[ -f $makefile ]]; then
    # shellcheck disable=SC2016 # a literal Makefile line
    grep -qF " \$(SOURCE_ROOT)/$repo/3DPARTY.md;" "$makefile" || { echo "FAIL: $makefile does not append the third-party list of $repo"; fail=1; }
  fi
done
# The npm packages of the server build, which document-server-package appends from license/server/
need bundle.bake.Dockerfile '^ *COPY --from=server \$\{BUILD_ROOT\}/licenses +/build/documentserver/server/license/server/$'
need orchestrated.bake.Dockerfile '^ *[^#]*/documentserver/license *$'
need orchestrated.bake.Dockerfile '^ *[^#]*/documentserver/MODIFICATIONS.txt \\$'
# Unchanged copies of Docker-Docs (REUSE.toml): the licence gate doesn't read them, so an edit
# must move them to the aggregate annotation and add our notice
root="$docker/../.."
for pinned in build/configs/orchestrated/nginx/nginx.conf:76b20716c025ded4026693305c0ca902251065b3 \
  build/scripts/orchestrated/sqlplus:34335646333754914aaea785f6b5d5fe29bdd38f; do
  [[ $(git hash-object "$root/${pinned%%:*}") == "${pinned##*:}" ]] \
    || { echo "FAIL: ${pinned%%:*} is no longer upstream's copy: add our notice and move it to the aggregate annotation in REUSE.toml"; fail=1; }
done

[[ $fail == 0 ]] && echo "licence-records tests passed"
exit "$fail"
