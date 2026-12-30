# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
# shellcheck shell=sh
#
# Sourced by the standalone image build and entrypoint. POSIX sh.
#
# fonts_fingerprint EO_ROOT: print a hash of the inputs of
# documentserver-generate-allfonts.sh: core-fonts and ../Data/custom-fonts (the
# script finds them next to the install dir, whatever DATA_DIR says), the folders
# allfontsgen scans with --use-system=true, CUSTOM_FONTS_PATH included, and the
# setting fonts.replacements: the one the script uses, from ../Data/runtime.json
# or else from local.json. Other settings do not count: runtime.json also changes
# with every other one.
# Symlinks are followed, as allfontsgen does. Only the metadata of fonts is read,
# so it costs milliseconds even with hundreds of them. The image build stores it
# next to the generated files; the entrypoint regenerates only when it differs.

fonts_fingerprint() {
  # %Ts, not %T@: image layers keep whole seconds only. Mode and owner decide
  # whether ds can read a font.
  {
    find -L "$1/core-fonts" "$1/../Data/custom-fonts" \
        /usr/share/fonts /usr/share/X11/fonts /usr/X11R6/lib/X11/fonts \
        /run/host/fonts /usr/local/share/fonts ${CUSTOM_FONTS_PATH:+"$CUSTOM_FONTS_PATH"} \
        -type f -printf '%p %s %Ts %m %U %G\n' 2>/dev/null \
      | LC_ALL=C sort
    # A file that is missing or no JSON has no list, as for the script.
    for fonts_config in "$1/../Data/runtime.json" "${EO_CONF:-/etc/euro-office/documentserver}/local.json"; do
      fonts_list=$(jq -c '.fonts.replacements | select(. != null)' "$fonts_config" 2>/dev/null) || fonts_list=
      [ -z "$fonts_list" ] || { echo "$fonts_list"; break; }
    done
  } \
    | md5sum \
    | cut -c1-32
}
