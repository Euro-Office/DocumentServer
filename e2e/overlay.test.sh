#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors
#
# Checks overlay.sh against a small image with the layout of the published one:
# sdkjs read-only and owned by ds, a second sdkjs folder under license/ and
# sdkjs/develop/, the server binaries and config owned by root.
#   bash e2e/overlay.test.sh
set -euo pipefail

cd "$(dirname "$0")"
tmp=$(mktemp -d)
base=eo-overlay-test-base:$$
tag=eo-overlay-test:$$
trap 'rm -rf "$tmp"; docker image rm -f "$base" "$tag" >/dev/null 2>&1 || true' EXIT

docker build -q -t "$base" - >/dev/null <<'EOF'
FROM ubuntu:24.04
RUN set -eu; useradd -r ds; r=/var/www/euro-office/documentserver; \
    mkdir -p $r/sdkjs/common $r/sdkjs/develop/sdkjs $r/license/sdkjs $r/server/DocService \
      $r/server/FileConverter/bin $r/server/tools /etc/euro-office/documentserver \
      /var/www/euro-office/documentserver-example; \
    echo old > $r/sdkjs/common/old.js; echo license > $r/license/sdkjs/LICENSE; \
    echo old > $r/server/DocService/docservice; echo old > $r/server/FileConverter/bin/x2t; \
    echo old > $r/server/FileConverter/bin/libkernel.so; echo old > $r/server/tools/allfontsgen; \
    echo '{}' > /etc/euro-office/documentserver/default.json; \
    echo old > /var/www/euro-office/documentserver-example/example; \
    chmod 755 $r/server/DocService/docservice $r/server/FileConverter/bin/x2t $r/server/tools/allfontsgen; \
    chmod 644 /etc/euro-office/documentserver/default.json $r/server/FileConverter/bin/libkernel.so; \
    for f in sdkjs/common/old.js sdkjs/common/new.js server/DocService/docservice; do echo gz > $r/$f.gz; done; \
    chown -R ds:ds $r/sdkjs; chmod -R a-w $r/sdkjs
EOF

mkdir -p "$tmp/sdkjs/common" "$tmp/core"
echo new > "$tmp/sdkjs/common/new.js"
echo new > "$tmp/docservice"
echo '{"new":1}' > "$tmp/default.json"
echo new > "$tmp/example"
echo new > "$tmp/core/x2t"
echo new > "$tmp/core/libkernel.so"
echo new > "$tmp/core/not-in-image"

fail=0
ok() { echo "ok   $1"; }
bad() { echo "::error::$1"; fail=1; }

if sh ./overlay.sh "$base" "$tag" "$tmp" \
  --tree sdkjs sdkjs \
  --file docservice server/DocService/docservice \
  --file default.json '{conf}/default.json' \
  --file example ../documentserver-example/example \
  --by-name core server >"$tmp/build.log" 2>&1; then
  ok "overlay with every operation builds"
else
  bad "overlay build failed: $(tail -20 "$tmp/build.log")"
fi

check() {
  docker run --rm --entrypoint bash "$tag" -c "$1" >/dev/null 2>&1
}
r=/var/www/euro-office/documentserver
check "[ \$(stat -c %U $r/sdkjs/common/new.js) = ds ] && [ \$(stat -c %U $r/sdkjs/common) = ds ] && grep -qx old $r/sdkjs/common/old.js" &&
  ok "--tree: new files in place, sdkjs still owned by ds" || bad "--tree: owner or content wrong"
check "runuser -u ds -- sh -c 'chmod -R u+w $r/sdkjs && echo x > $r/sdkjs/common/AllFonts.js'" &&
  ok "--tree: ds can write sdkjs/common, as the font generator does" || bad "--tree: ds cannot write sdkjs/common"
check "[ ! -e $r/license/sdkjs/common ] && [ ! -e $r/sdkjs/develop/sdkjs/common ]" &&
  ok "the other sdkjs folders are left alone" || bad "an sdkjs folder under license/ or develop/ was overlaid"
check "grep -qx new $r/server/DocService/docservice && [ \"\$(stat -c '%U %a' $r/server/DocService/docservice)\" = 'root 755' ]" &&
  ok "--file: replaced, owner and mode kept" || bad "--file: content, owner or mode wrong"
check "grep -q new /etc/euro-office/documentserver/default.json && [ \$(stat -c %a /etc/euro-office/documentserver/default.json) = 644 ]" &&
  ok "--file: {conf}/ is the config folder" || bad "--file: {conf}/default.json not replaced"
check "grep -qx new /var/www/euro-office/documentserver-example/example" &&
  ok "--file: a path next to the install folder" || bad "--file: ../documentserver-example/example not replaced"
check "grep -qx new $r/server/FileConverter/bin/x2t && grep -qx new $r/server/FileConverter/bin/libkernel.so && [ \$(stat -c %a $r/server/FileConverter/bin/libkernel.so) = 644 ] && grep -qx old $r/server/tools/allfontsgen" &&
  ok "--by-name: same-named files replaced with their mode, others kept" || bad "--by-name: wrong files replaced"
check "[ ! -e $r/sdkjs/common/new.js.gz ] && [ ! -e $r/server/DocService/docservice.gz ] && [ -e $r/sdkjs/common/old.js.gz ]" &&
  ok "the .gz of a replaced file is removed, others kept" || bad "a .gz of a replaced file was kept, or another removed"
check "[ ! -e /tmp/overlay.sh ] && [ ! -e /tmp/overlay-src ]" &&
  ok "no overlay files left in the image" || bad "overlay files left in /tmp"

must_fail() {
  local name=$1
  shift
  if sh ./overlay.sh "$base" "$tag" "$tmp" "$@" >"$tmp/fail.log" 2>&1; then
    bad "$name: build passed"
  else
    ok "$name: build fails"
  fi
}
mkdir -p "$tmp/nothing"
echo x > "$tmp/nothing/unknown-name"
must_fail "--by-name without a match" --by-name nothing server
must_fail "--file onto a missing file" --file docservice server/DocService/missing
must_fail "--tree onto a missing folder" --tree sdkjs web-apps
must_fail "an unknown operation" --copy sdkjs sdkjs

exit "$fail"
