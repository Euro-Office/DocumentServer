# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
# shellcheck shell=sh
#
# Sourced by the standalone image build and entrypoint. POSIX sh.
#
# fonts_fingerprint EO_ROOT: print a hash of the inputs of
# documentserver-generate-allfonts.sh: core-fonts, ../Data/custom-fonts and
# ../Data/font-replacements.txt (the script finds them next to the install dir,
# whatever DATA_DIR says) and the system fonts it scans with --use-system=true.
# Symlinks are followed, as allfontsgen does. Paths, sizes and mtimes only, so
# it costs milliseconds even with hundreds of fonts. The image build stores it
# next to the generated files; the entrypoint regenerates only when it differs.

fonts_fingerprint() {
  find -L "$1/core-fonts" "$1/../Data/custom-fonts" "$1/../Data/font-replacements.txt" \
      /usr/share/fonts /usr/local/share/fonts \
      -type f -printf '%p %s %T@\n' 2>/dev/null \
    | LC_ALL=C sort \
    | md5sum \
    | cut -c1-32
}
