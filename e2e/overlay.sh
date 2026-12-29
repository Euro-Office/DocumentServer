#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors
#
# Builds an e2e image from a published DocumentServer image with freshly built
# files of one component on top. Used by the e2e workflows of the component
# repositories (sdkjs, web-apps, server, core, document-server-integration) and
# by this repository's own e2e job, so they all overlay the same way.
#
#   overlay.sh BASE_IMAGE TAG CONTEXT_DIR OPERATION SRC DEST [OPERATION SRC DEST ...]
#
# SRC is relative to CONTEXT_DIR. DEST is relative to the install folder
# /var/www/<brand>/documentserver, or starts with {conf}/ for the config folder
# /etc/<brand>/documentserver. Operations:
#
#   --tree SRC DEST     copy the folder SRC over the existing folder DEST
#   --file SRC DEST     replace the existing file DEST with the file SRC
#   --by-name SRC DEST  replace every file under DEST that has the name of a
#                       file in the folder SRC; at least one must match
#
# Overlaid files keep the owner (and for --file and --by-name the mode) of what
# they replace: the image's own scripts run as that owner, e.g. the font
# generator writes into sdkjs as ds. A DEST that does not exist fails the build,
# so a change of the image layout cannot go unnoticed.
set -eu

die() {
  echo "overlay.sh: $*" >&2
  exit 1
}

# Runs inside the image, as root, from the RUN step below.
apply() {
  src=$1
  shift
  roots=$(find /var/www -mindepth 3 -maxdepth 3 -type d -path '/var/www/*/documentserver/sdkjs')
  [ "$(printf '%s\n' "$roots" | grep -c .)" = 1 ] ||
    die "expected one /var/www/<brand>/documentserver/sdkjs, found: ${roots:-none}"
  root=${roots%/sdkjs}
  conf=/etc/${root#/var/www/}

  while [ $# -gt 0 ]; do
    op=$1 from=$src/$2
    case $3 in
      '{conf}/'*) to=$conf/${3#'{conf}/'} ;;
      *) to=$root/$3 ;;
    esac
    shift 3
    case $op in
      --tree)
        [ -d "$from" ] || die "$op: no folder $from"
        [ -d "$to" ] || die "$op: no folder $to in the image"
        owner=$(stat -c %u:%g "$to")
        # nginx gzip_static would serve the image's .gz instead of a new file.
        (cd "$from" && find . -type f) | while IFS= read -r f; do rm -f "$to/$f.gz"; done
        cp -a "$from/." "$to/"
        chown -R "$owner" "$to"
        echo "overlaid folder $to ($owner)"
        ;;
      --file)
        [ -f "$from" ] || die "$op: no file $from"
        replace "$from" "$to"
        ;;
      --by-name)
        [ -d "$from" ] || die "$op: no folder $from"
        [ -d "$to" ] || die "$op: no folder $to in the image"
        count=0
        find "$from" -type f > /tmp/overlay-files
        while IFS= read -r f; do
          find "$to" -type f -name "$(basename "$f")" > /tmp/overlay-targets
          while IFS= read -r t; do
            replace "$f" "$t"
            count=$((count + 1))
          done < /tmp/overlay-targets
        done < /tmp/overlay-files
        rm -f /tmp/overlay-files /tmp/overlay-targets
        [ "$count" -gt 0 ] || die "$op: no file under $to has the name of a file in $from"
        ;;
    esac
  done
}

replace() {
  [ -f "$2" ] || die "no file $2 in the image"
  set -- "$1" "$2" "$(stat -c %u "$2")" "$(stat -c %g "$2")" "$(stat -c %a "$2")"
  install -o "$3" -g "$4" -m "$5" "$1" "$2"
  rm -f "$2.gz"
  echo "overlaid $2 ($3:$4 $5)"
}

if [ "${1:-}" = --apply ]; then
  shift
  apply "$@"
  exit 0
fi

[ $# -ge 6 ] && [ $(($# % 3)) = 0 ] ||
  die "usage: overlay.sh BASE_IMAGE TAG CONTEXT_DIR OPERATION SRC DEST [OPERATION SRC DEST ...]"
base=$1 tag=$2 context=$3
shift 3
[ -d "$context" ] || die "no folder $context"
for arg in "$@"; do
  case $arg in
    *[[:space:]]*) die "no spaces in operations: '$arg'" ;;
  esac
done
i=0
for arg in "$@"; do
  if [ $((i % 3)) = 0 ]; then
    case $arg in
      --tree | --file | --by-name) ;;
      *) die "unknown operation $arg" ;;
    esac
  fi
  i=$((i + 1))
done

case $base in
  *[[:space:]]*) die "no spaces in the base image: '$base'" ;;
esac

# shellcheck disable=SC2016 # OPERATIONS expands in the image, not here
printf '%s\n' \
  "FROM $base" \
  'ARG OPERATIONS' \
  'COPY --from=overlay-tool overlay.sh /tmp/overlay.sh' \
  'COPY . /tmp/overlay-src/' \
  'RUN sh /tmp/overlay.sh --apply /tmp/overlay-src ${OPERATIONS} && rm -rf /tmp/overlay.sh /tmp/overlay-src' |
  docker build \
    --build-context "overlay-tool=$(cd "$(dirname "$0")" && pwd)" \
    --build-arg "OPERATIONS=$*" \
    -t "$tag" \
    -f - "$context"
