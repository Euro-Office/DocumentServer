# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
# shellcheck shell=sh
#
# Sourced by the standalone image build and entrypoint. POSIX sh.
#
# fonts_fingerprint DATA_DIR: print a hash of the inputs of
# documentserver-generate-allfonts.sh (custom fonts in DATA_DIR/custom-fonts
# and the system fonts it scans with --use-system=true). Paths, sizes and
# mtimes only, so it costs milliseconds even with hundreds of fonts. The image
# build stores it next to the generated files; the entrypoint regenerates
# only when it differs.

fonts_fingerprint() {
  find "$1/custom-fonts" /usr/share/fonts /usr/local/share/fonts \
      -type f -printf '%p %s %T@\n' 2>/dev/null \
    | LC_ALL=C sort \
    | md5sum \
    | cut -c1-32
}
