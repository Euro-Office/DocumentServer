#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Euro-Office contributors
# SPDX-License-Identifier: AGPL-3.0-only
set -euo pipefail

# Called only by entrypoint.tests.sh --services in a fresh, disposable container.
[[ -f /.dockerenv && $(id -u) == 0 ]] || {
  echo 'This harness requires a disposable Docker container running as root.' >&2
  exit 1
}

stub_dir=$(mktemp -d)
cat >"$stub_dir/service" <<'EOF'
#!/bin/sh
printf 'service %s\n' "$*" >>"$ENTRYPOINT_CALLS"
EOF
cat >"$stub_dir/handoff" <<'EOF'
#!/bin/sh
printf 'handoff -- /usr/bin/supervisord\n' >>"$ENTRYPOINT_CALLS"
if [ -n "${ENTRYPOINT_SUPERVISORD_SLEEP:-}" ]; then
  trap 'printf "supervisord TERM\n" >>"$ENTRYPOINT_CALLS"; exit 0' TERM INT
  while :; do sleep 0.1; done
fi
EOF
cat >"$stub_dir/curl" <<'EOF'
#!/bin/sh
printf 'curl %s\n' "$*" >>"$ENTRYPOINT_CALLS"
if [ -n "${ENTRYPOINT_PREPARE_SLEEP:-}" ]; then
  sleep "$ENTRYPOINT_PREPARE_SLEEP"
fi
exit "${ENTRYPOINT_CURL_EXIT:-0}"
EOF
# The installed helper edits the image's application configuration. This test
# only needs the entrypoint's own configuration generation and service choices.
printf '#!/bin/sh\nexit 0\n' >"$stub_dir/documentserver-update-securelink.sh"
# Font generation must not be needed for a normal start, and a failing run is
# exercised separately: replace the real generator with a failing stub.
cat >/usr/bin/documentserver-generate-allfonts.sh <<'EOF'
#!/bin/sh
printf 'generate-allfonts %s\n' "$*" >>"$ENTRYPOINT_CALLS"
echo 'simulated font generation failure' >&2
exit 1
EOF
chmod +x /usr/bin/documentserver-generate-allfonts.sh
chmod +x "$stub_dir/"*
ln -sf "$stub_dir/handoff" /usr/bin/supervisord
export PATH="$stub_dir:$PATH"

exec bash "$(dirname "$0")/entrypoint.tests.sh" --container-services
