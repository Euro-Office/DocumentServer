# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
# shellcheck shell=sh
#
# Sourced by the standalone entrypoint. POSIX sh.
#
# ensure_log_dirs CONF_DIR: create the parent directory of every
# stdout_logfile/stderr_logfile in CONF_DIR/*.conf. supervisord refuses to
# start a program whose log directory is missing, which is the case when an
# empty bind mount covers $EO_LOG. %(ENV_EO_LOG)s expands to $EO_LOG.

ensure_log_dirs() {
  sed -n 's/^std[a-z]*_logfile[[:space:]]*=[[:space:]]*//p' "$1"/*.conf 2>/dev/null \
    | sed "s|%(ENV_EO_LOG)s|${EO_LOG}|g" \
    | while IFS= read -r _ld_file; do
        case "$_ld_file" in
          /*) mkdir -p "${_ld_file%/*}" ;;
        esac
      done
}

# root_own_log_dirs: give $EO_LOG and everything in it to root, without write
# access for group or others. supervisord and the nginx master run as root and
# open the log files here, while the services log to the console, so no
# service account writes here. Anything that is not a plain file or folder
# is removed, not followed. A linked $EO_LOG itself is followed.
root_own_log_dirs() {
  [ -d "$EO_LOG" ] || return 0
  find -H "$EO_LOG" -mindepth 1 \( ! -type f ! -type d -o -type f -links +1 \) -delete \
    || echo "WARNING: could not clean up ${EO_LOG}." >&2
  find -H "$EO_LOG" \( -type f -o -type d \) -exec chown root:root {} + -exec chmod go-w {} + \
    || echo "WARNING: could not give ${EO_LOG} to root." >&2
}
