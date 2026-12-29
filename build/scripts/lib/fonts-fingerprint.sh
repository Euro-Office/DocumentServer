# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
# shellcheck shell=sh
#
# Sourced by the standalone image build and entrypoint. POSIX sh.
#
# fonts_fingerprint EO_ROOT: print a hash of the inputs of
# documentserver-generate-allfonts.sh: core-fonts, ../Data/custom-fonts and
# ../Data/font-replacements.txt (the script finds them next to the install dir,
# whatever DATA_DIR says) and the folders allfontsgen scans with
# --use-system=true, CUSTOM_FONTS_PATH included.
# Symlinks are followed, as allfontsgen does. Only metadata is read, so
# it costs milliseconds even with hundreds of fonts. The image build stores it
# next to the generated files; the entrypoint regenerates only when it differs.

fonts_fingerprint() {
  # %Ts, not %T@: image layers keep whole seconds only. Mode and owner decide
  # whether ds can read a font.
  find -L "$1/core-fonts" "$1/../Data/custom-fonts" "$1/../Data/font-replacements.txt" \
      /usr/share/fonts /usr/share/X11/fonts /usr/X11R6/lib/X11/fonts \
      /run/host/fonts /usr/local/share/fonts ${CUSTOM_FONTS_PATH:+"$CUSTOM_FONTS_PATH"} \
      -type f -printf '%p %s %Ts %m %U %G\n' 2>/dev/null \
    | LC_ALL=C sort \
    | md5sum \
    | cut -c1-32
}
