#!/bin/sh
# SPDX-FileCopyrightText: Euro-Office contributors
# Modified by Euro-Office contributors, see MODIFICATIONS.txt

set -e

# --------------------------------------------------------------------
# Paths
# --------------------------------------------------------------------
EO_ROOT="${EO_ROOT:-/var/www/euro-office/documentserver}"
EO_LOG="${EO_LOG:-/var/log/euro-office/documentserver}"
EO_CONF="${EO_CONF:-/etc/euro-office/documentserver}"
# A branded image (e.g. nextcloud-office) installs under its own name and
# sets COMPANY_NAME_LOW, so derive the paths it does not set itself.
EO_LIB="${EO_LIB:-/var/lib/${COMPANY_NAME_LOW:-euro-office}/documentserver}"
DATA_DIR="${DATA_DIR:-/var/www/${COMPANY_NAME_LOW:-euro-office}/Data}"
LEGACY_DATA_DIR="/var/www/euro-office/Data"
PRIVATE_DIR="${DATA_DIR}/.private"
CONFIG_FILE="${EO_CONF}/local.json"
LOG4JS_CONFIG="${EO_CONF}/log4js/production.json"
EXAMPLE_CONF_DIR="${EO_CONF}-example"
EXAMPLE_LOCAL="${EXAMPLE_CONF_DIR}/local.json"
NGINX_CONFIG_PATH="/etc/nginx/nginx.conf"
NGINX_DS_DIR="${EO_CONF}/nginx"
NGINX_DS_CONF="${NGINX_DS_DIR}/ds.conf"
NGINX_DS_COMMON_CONF="${NGINX_DS_DIR}/includes/ds-common.conf"
NGINX_DS_SSL_TMPL="${NGINX_DS_DIR}/ds-ssl.conf.tmpl"
SUPERVISOR_CONF_DIR="/etc/supervisor/conf.d"

# --------------------------------------------------------------------
# Normalize boolean env vars before the defaults below, so a value that is
# not recognized falls back to the variable's own default.
# --------------------------------------------------------------------
BOOL_HELPER="${BOOL_HELPER:-$(dirname "$0")/../lib/bool.sh}"
[ -r "$BOOL_HELPER" ] || BOOL_HELPER=/usr/local/lib/euro-office/bool.sh
. "$BOOL_HELPER"
LOG_DIRS_HELPER="${LOG_DIRS_HELPER:-$(dirname "$0")/../lib/log-dirs.sh}"
[ -r "$LOG_DIRS_HELPER" ] || LOG_DIRS_HELPER=/usr/local/lib/euro-office/log-dirs.sh
. "$LOG_DIRS_HELPER"
FONTS_FINGERPRINT_HELPER="${FONTS_FINGERPRINT_HELPER:-$(dirname "$0")/../lib/fonts-fingerprint.sh}"
[ -r "$FONTS_FINGERPRINT_HELPER" ] || FONTS_FINGERPRINT_HELPER=/usr/local/lib/euro-office/fonts-fingerprint.sh
. "$FONTS_FINGERPRINT_HELPER"
require_bool JWT_ENABLED JWT_ENABLED_INBOX JWT_ENABLED_OUTBOX
normalize_bool JWT_IN_BODY \
  WOPI_ENABLED PLUGINS_ENABLED PLUGINS_UPDATE_ON_START METRICS_ENABLED GENERATE_FONTS \
  NGINX_ACCESS_LOG ONLYOFFICE_HTTPS_HSTS_ENABLED \
  USE_UNAUTHORIZED_STORAGE ALLOW_PRIVATE_IP_ADDRESS ALLOW_META_IP_ADDRESS \
  ADMINPANEL_ENABLED EXAMPLE_ENABLED AUTO_ASSEMBLY_ENABLED ACCEPT_MSCOREFONTS_EULA

# --------------------------------------------------------------------
# Defaults (aligned with upstream run-document-server.sh)
# --------------------------------------------------------------------
JWT_ENABLED="${JWT_ENABLED:-true}"
JWT_HEADER="${JWT_HEADER:-Authorization}"
JWT_IN_BODY="${JWT_IN_BODY:-false}"

DB_TYPE="${DB_TYPE:-postgres}"
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-eurooffice}"
DB_USER="${DB_USER:-eurooffice}"

AMQP_HOST="${AMQP_HOST:-localhost}"
AMQP_PORT="${AMQP_PORT:-5672}"
# Seconds to wait for the bundled RabbitMQ to report itself ready (start_rabbitmq).
AMQP_START_TIMEOUT="${AMQP_START_TIMEOUT:-60}"

REDIS_SERVER_HOST="${REDIS_SERVER_HOST:-localhost}"
REDIS_SERVER_PORT="${REDIS_SERVER_PORT:-6379}"

REDIS_TOPOLOGY_HELPER="${REDIS_TOPOLOGY_HELPER:-$(dirname "$0")/../redis-topology.sh}"
[ -r "$REDIS_TOPOLOGY_HELPER" ] || REDIS_TOPOLOGY_HELPER=/usr/local/lib/euro-office/redis-topology.sh
. "$REDIS_TOPOLOGY_HELPER"
REDIS_SENTINEL_GROUP_NAME_OVERRIDE="${REDIS_SENTINEL_GROUP_NAME:-}"
# The bundled Redis on localhost is never a Sentinel; see redis_topology_init.
# REDIS_SENTINEL_* settings without REDIS_SENTINEL_NODES still apply to a
# Sentinel configured in local.json or NODE_CONFIG. An invalid NODE_CONFIG is
# reported below.
REDIS_SENTINEL_LOCAL_FALLBACK=false
REDIS_SENTINEL_IN_CONFIG=false
redis_config_override="${NODE_CONFIG:-}"
[ -n "$redis_config_override" ] || redis_config_override='{}'
if [ "$(printf '%s\n' "$redis_config_override" |
  redis_effective_topology "$CONFIG_FILE" 2>/dev/null)" = sentinel ]; then
  REDIS_SENTINEL_IN_CONFIG=true
fi
unset redis_config_override
redis_topology_init

# Keep environment-derived Redis settings out of local.json. A mounted config
# may outlive the container, so writing a topology there would make removing or
# switching REDIS_* variables ineffective on the next start.
REDIS_SENTINEL_OPTIONS_JSON=null
if [ "$REDIS_SENTINEL_REQUESTED" = true ]; then
  if [ -n "$REDIS_SENTINEL_GROUP_NAME_OVERRIDE" ]; then
    sentinel_name="$REDIS_SENTINEL_GROUP_NAME"
  else
    sentinel_name=$(redis_config_file_json "$CONFIG_FILE" 2>/dev/null |
      jq -r '.services?.CoAuthoring?.redis?.optionsSentinel?.name? // "mymaster"')
  fi
  REDIS_SENTINEL_OPTIONS_JSON=$(redis_build_sentinel_options \
    "$sentinel_name" "$REDIS_SENTINEL_NODES_JSON" \
    "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PASS:-}" "${REDIS_SERVER_DB:-}" \
    "$REDIS_SENTINEL_USER" "$REDIS_SENTINEL_PASS")
fi
REDIS_CLUSTER_OPTIONS_JSON=null
if [ -n "${REDIS_CLUSTER_NODES:-}" ]; then
  REDIS_CLUSTER_OPTIONS_JSON=$(redis_build_cluster_options "$REDIS_CLUSTER_NODES_JSON" \
    "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PASS:-}")
fi
REDIS_BASE_OPTIONS_JSON=$(redis_build_base_options \
  "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PASS:-}" "${REDIS_SERVER_DB:-}")
REDIS_SECTION_JSON=$(printf '%s\n%s\n%s\n' \
  "$REDIS_BASE_OPTIONS_JSON" "$REDIS_SENTINEL_OPTIONS_JSON" "$REDIS_CLUSTER_OPTIONS_JSON" |
  redis_build_section "$REDIS_SERVER_HOST" "$REDIS_SERVER_PORT")
unset REDIS_BASE_OPTIONS_JSON REDIS_SENTINEL_OPTIONS_JSON REDIS_CLUSTER_OPTIONS_JSON

NODE_CONFIG_OVERRIDE="${NODE_CONFIG:-}"
[ -n "$NODE_CONFIG_OVERRIDE" ] || NODE_CONFIG_OVERRIDE='{}'
if ! printf '%s\n' "$NODE_CONFIG_OVERRIDE" | jq -es 'length == 1 and (.[0] | type) == "object"' >/dev/null 2>&1; then
  echo 'Supplied NODE_CONFIG must be a valid JSON object.' >&2
  exit 1
fi
# The documents go to jq on stdin, never on its command line. See
# redis_merge_node_config for the Redis-specific steps.
NODE_CONFIG=$(printf '{"services":{"CoAuthoring":{"redis":%s}}}\n%s\n' \
  "$REDIS_SECTION_JSON" "$NODE_CONFIG_OVERRIDE" |
  redis_merge_node_config "$CONFIG_FILE")
export NODE_CONFIG
unset NODE_CONFIG_OVERRIDE REDIS_SECTION_JSON

REDIS_TOPOLOGY=$(printf '%s' "$NODE_CONFIG" | redis_effective_topology "$CONFIG_FILE")
REDIS_TOPOLOGY_CONFIGURED=false
[ "$REDIS_TOPOLOGY" != standalone ] && REDIS_TOPOLOGY_CONFIGURED=true

WOPI_ENABLED="${WOPI_ENABLED:-false}"
PLUGINS_ENABLED="${PLUGINS_ENABLED:-true}"
PLUGINS_UPDATE_ON_START="${PLUGINS_UPDATE_ON_START:-false}"
PLUGINS_INSTALL="${PLUGINS_INSTALL:-}"
METRICS_ENABLED="${METRICS_ENABLED:-false}"
METRICS_HOST="${METRICS_HOST:-localhost}"
METRICS_PORT="${METRICS_PORT:-8125}"
METRICS_PREFIX="${METRICS_PREFIX:-ds.}"
GENERATE_FONTS="${GENERATE_FONTS:-true}"
ACCEPT_MSCOREFONTS_EULA="${ACCEPT_MSCOREFONTS_EULA:-false}"

MAX_FILE_SIZE="${MAX_FILE_SIZE:-104857600}"

NGINX_WORKER_PROCESSES="${NGINX_WORKER_PROCESSES:-1}"
NGINX_ACCESS_LOG="${NGINX_ACCESS_LOG:-false}"
NGINX_CLIENT_MAX_BODY_SIZE="${NGINX_CLIENT_MAX_BODY_SIZE:-100m}"
SSL_VERIFY_CLIENT="${SSL_VERIFY_CLIENT:-off}"
ONLYOFFICE_HTTPS_HSTS_ENABLED="${ONLYOFFICE_HTTPS_HSTS_ENABLED:-true}"
ONLYOFFICE_HTTPS_HSTS_MAXAGE="${ONLYOFFICE_HTTPS_HSTS_MAXAGE:-31536000}"

USE_UNAUTHORIZED_STORAGE="${USE_UNAUTHORIZED_STORAGE:-false}"
ALLOW_PRIVATE_IP_ADDRESS="${ALLOW_PRIVATE_IP_ADDRESS:-false}"
ALLOW_META_IP_ADDRESS="${ALLOW_META_IP_ADDRESS:-false}"
ALLOW_LOCAL_NETWORK_ACCESS_IFRAMES="${ALLOW_LOCAL_NETWORK_ACCESS_IFRAMES:-false}"
ADMINPANEL_ENABLED="${ADMINPANEL_ENABLED:-false}"
EXAMPLE_ENABLED="${EXAMPLE_ENABLED:-false}"

# Optional periodic assembly of open documents (server default: disabled).
# Only written to the config when set, so the server's own default stays intact.
AUTO_ASSEMBLY_INTERVAL="${AUTO_ASSEMBLY_INTERVAL:-}"

# --------------------------------------------------------------------
# Validate DB type (standalone image only supports postgres)
# --------------------------------------------------------------------
if [ "$DB_TYPE" != "postgres" ]; then
  echo "ERROR: only DB_TYPE=postgres is supported in the standalone image (got '$DB_TYPE'). Use the cluster image for other database types." >&2
  exit 1
fi

# --------------------------------------------------------------------
# Deprecation aliases — copy old var into upstream-named var if the new
# one is empty, and emit a warning.
# --------------------------------------------------------------------
deprecated_var() {
  old=$1
  new=$2
  old_val=$(eval "printf '%s' \"\${$old:-}\"")
  new_val=$(eval "printf '%s' \"\${$new:-}\"")
  if [ -n "$old_val" ]; then
    echo "WARNING: ${old} is deprecated, use ${new} instead" >&2
    if [ -z "$new_val" ]; then
      eval "$new=\"\$old_val\""
    fi
  fi
}
deprecated_var DB_PASSWORD DB_PWD

# --------------------------------------------------------------------
# Persisted secrets under $DATA_DIR/.private (volume-mountable).
# --------------------------------------------------------------------
if [ "$DATA_DIR" != "$LEGACY_DATA_DIR" ] && [ -d "${LEGACY_DATA_DIR}/.private" ]; then
  echo "WARNING: ${LEGACY_DATA_DIR} is no longer read by this image. Mount that volume at ${DATA_DIR} instead, or generated secrets are regenerated." >&2
fi
mkdir -p "$PRIVATE_DIR"
chmod 700 "$PRIVATE_DIR" 2>/dev/null || true

random_str() {
  tr -dc 'A-Za-z0-9' </dev/urandom | head -c "$1"
}

JWT_MESSAGE=""
JWT_SECRET_FILE="${PRIVATE_DIR}/jwt_secret"
if [ -z "${JWT_SECRET:-}" ]; then
  if [ -s "$JWT_SECRET_FILE" ]; then
    JWT_SECRET=$(cat "$JWT_SECRET_FILE")
  else
    JWT_SECRET=$(random_str 32)
    printf '%s' "$JWT_SECRET" > "$JWT_SECRET_FILE"
    chmod 600 "$JWT_SECRET_FILE"
    JWT_MESSAGE="JWT is enabled by default. A random secret was generated and stored in ${JWT_SECRET_FILE}. Mount ${DATA_DIR} as a volume to persist it across restarts."
  fi
fi
JWT_SECRET_INBOX="${JWT_SECRET_INBOX:-$JWT_SECRET}"
JWT_SECRET_OUTBOX="${JWT_SECRET_OUTBOX:-$JWT_SECRET}"
JWT_ENABLED_INBOX="${JWT_ENABLED_INBOX:-$JWT_ENABLED}"
JWT_ENABLED_OUTBOX="${JWT_ENABLED_OUTBOX:-$JWT_ENABLED}"
JWT_HEADER_INBOX="${JWT_HEADER_INBOX:-$JWT_HEADER}"
JWT_HEADER_OUTBOX="${JWT_HEADER_OUTBOX:-$JWT_HEADER}"

SECURE_LINK_SECRET_FILE="${PRIVATE_DIR}/secure_link_secret"
if [ -z "${SECURE_LINK_SECRET:-}" ]; then
  if [ -s "$SECURE_LINK_SECRET_FILE" ]; then
    SECURE_LINK_SECRET=$(cat "$SECURE_LINK_SECRET_FILE")
  else
    SECURE_LINK_SECRET=$(random_str 20)
    printf '%s' "$SECURE_LINK_SECRET" > "$SECURE_LINK_SECRET_FILE"
    chmod 600 "$SECURE_LINK_SECRET_FILE"
  fi
fi
# The secret ends up in nginx's "set $secure_link_secret ...;" line through sed.
# A backslash, comma, &, ;, #, $, quote, brace or whitespace there breaks that
# line, so every download fails while /healthcheck still reports OK.
case "$SECURE_LINK_SECRET" in
  *[!A-Za-z0-9._~+=/:@%!*^-]*)
    echo "ERROR: SECURE_LINK_SECRET may only contain letters, digits and . _ ~ + = / : @ % ! * ^ -" >&2
    exit 1
    ;;
esac

# --------------------------------------------------------------------
# WOPI keypair (only generate/read when WOPI_ENABLED=true).
# --------------------------------------------------------------------
WOPI_PRIVATE_KEY="${DATA_DIR}/wopi_private.key"
WOPI_PUBLIC_KEY="${DATA_DIR}/wopi_public.key"
WOPI_MODULUS=""
WOPI_EXPONENT=""
WOPI_PRIVATE_KEY_DATA=""
WOPI_PUBLIC_KEY_DATA=""
if [ "$WOPI_ENABLED" = "true" ]; then
  if [ ! -f "$WOPI_PRIVATE_KEY" ]; then
    echo "Generating WOPI private key..."
    openssl genpkey -algorithm RSA -outform PEM -out "$WOPI_PRIVATE_KEY" >/dev/null 2>&1
  fi
  chmod 600 "$WOPI_PRIVATE_KEY" 2>/dev/null || true
  if [ ! -f "$WOPI_PUBLIC_KEY" ]; then
    echo "Generating WOPI public key..."
    openssl rsa -RSAPublicKey_out -in "$WOPI_PRIVATE_KEY" -outform "MS PUBLICKEYBLOB" -out "$WOPI_PUBLIC_KEY" >/dev/null 2>&1
  fi
  WOPI_MODULUS=$(openssl rsa -pubin -inform "MS PUBLICKEYBLOB" -modulus -noout -in "$WOPI_PUBLIC_KEY" | sed 's/Modulus=//' | xxd -r -p | openssl base64 -A)
  WOPI_EXPONENT=$(openssl rsa -pubin -inform "MS PUBLICKEYBLOB" -text -noout -in "$WOPI_PUBLIC_KEY" | grep -oP '(?<=Exponent: )\d+')
  WOPI_PRIVATE_KEY_DATA=$(cat "$WOPI_PRIVATE_KEY")
  WOPI_PUBLIC_KEY_DATA=$(openssl base64 -in "$WOPI_PUBLIC_KEY" -A)
fi

# --------------------------------------------------------------------
# Wait for remote services if not localhost.
# --------------------------------------------------------------------
waiting_for_connection() {
  host=$1; port=$2
  until nc -z -w 3 "$host" "$port" 2>/dev/null; do
    >&2 echo "Waiting for $host:$port..."
    sleep 1
  done
}

[ "$DB_HOST" != "localhost" ] && waiting_for_connection "$DB_HOST" "$DB_PORT"
[ "$REDIS_SERVER_HOST" != "localhost" ] && [ "$REDIS_TOPOLOGY_CONFIGURED" != true ] && \
  waiting_for_connection "$REDIS_SERVER_HOST" "$REDIS_SERVER_PORT"
if [ -n "${AMQP_URI:-}" ]; then
  : # caller picks their host; we don't parse the URI here
elif [ "$AMQP_HOST" != "localhost" ]; then
  waiting_for_connection "$AMQP_HOST" "$AMQP_PORT"
fi

# --------------------------------------------------------------------
# Build jq filter to update ${CONFIG_FILE}.
#
# Booleans are coerced via string comparison ($var == "true") so malformed
# input degrades to false rather than crashing jq.
#
# Secrets come in through jq's environment ($ENV), not through --arg: the
# arguments of a process can be read by other users of the host and end up
# in process audit logs, its environment can't and doesn't.
# --------------------------------------------------------------------
jq_filter='$ENV.EO_JQ_JWT_SECRET as $jwtSecret
  | $ENV.EO_JQ_JWT_SECRET_INBOX as $jwtSecretInbox
  | $ENV.EO_JQ_JWT_SECRET_OUTBOX as $jwtSecretOutbox
  | $ENV.EO_JQ_DB_PASS as $dbPass
  | $ENV.EO_JQ_AMQP_URI as $amqpUri
  | $ENV.EO_JQ_WOPI_PRIV as $wopiPriv
  | $ENV.EO_JQ_SECURE_LINK_SECRET as $secureLinkSecret
  | $ENV.EO_JQ_AUTO_ASSEMBLY_ENABLED as $autoAssemblyEnabled
  | $ENV.EO_JQ_AUTO_ASSEMBLY_INTERVAL as $autoAssemblyInterval
  | .'

jq_set() { jq_filter="$jq_filter | $*"; }

# JWT enable
jq_set '.services.CoAuthoring.token.enable.browser         = ($jwtEnabled       == "true")'
jq_set '.services.CoAuthoring.token.enable.request.inbox   = ($jwtEnabledInbox  == "true")'
jq_set '.services.CoAuthoring.token.enable.request.outbox  = ($jwtEnabledOutbox == "true")'
jq_set '.services.CoAuthoring.token.inbox.inBody           = ($jwtInBody        == "true")'
jq_set '.services.CoAuthoring.token.outbox.inBody          = ($jwtInBody        == "true")'

# JWT secrets / headers
jq_set '.services.CoAuthoring.secret.browser.string = $jwtSecret'
jq_set '.services.CoAuthoring.secret.session.string = $jwtSecret'
jq_set '.services.CoAuthoring.secret.inbox.string   = $jwtSecretInbox'
jq_set '.services.CoAuthoring.secret.outbox.string  = $jwtSecretOutbox'
jq_set '.services.CoAuthoring.token.inbox.header    = $jwtHeaderInbox'
jq_set '.services.CoAuthoring.token.outbox.header   = $jwtHeaderOutbox'

# DB
jq_set '.services.CoAuthoring.sql.type   = $dbType'
jq_set '.services.CoAuthoring.sql.dbHost = $dbHost'
jq_set '.services.CoAuthoring.sql.dbPort = ($dbPort | tonumber? // $dbPort)'
jq_set '.services.CoAuthoring.sql.dbName = $dbName'
jq_set '.services.CoAuthoring.sql.dbUser = $dbUser'
[ -n "${DB_PWD:-}" ] && jq_set '.services.CoAuthoring.sql.dbPass = $dbPass'

# AMQP / RabbitMQ
if [ -n "${AMQP_URI:-}" ]; then
  jq_set '.rabbitmq.url = $amqpUri'
elif [ "$AMQP_HOST" != "localhost" ]; then
  jq_set '.rabbitmq.url = $amqpUri'
fi

# WOPI
jq_set '.wopi.enable = ($wopiEnabled == "true")'
if [ "$WOPI_ENABLED" = "true" ]; then
  jq_set '.wopi.privateKey    = $wopiPriv'
  jq_set '.wopi.privateKeyOld = $wopiPriv'
  jq_set '.wopi.publicKey     = $wopiPub'
  jq_set '.wopi.publicKeyOld  = $wopiPub'
  jq_set '.wopi.modulus       = $wopiMod'
  jq_set '.wopi.modulusOld    = $wopiMod'
  jq_set '.wopi.exponent      = ($wopiExp | tonumber? // $wopiExp)'
  jq_set '.wopi.exponentOld   = ($wopiExp | tonumber? // $wopiExp)'
fi

# Secret of the signed links to cached files. Replaces the whole storage
# block, as documentserver-update-securelink.sh did.
jq_set '.storage = { "fs": { "secretString": $secureLinkSecret } }'

# Request filtering
[ "$USE_UNAUTHORIZED_STORAGE" = "true" ] && \
  jq_set '.services.CoAuthoring.requestDefaults.rejectUnauthorized = false'
[ "$ALLOW_PRIVATE_IP_ADDRESS" = "true" ] && \
  jq_set '.services.CoAuthoring["request-filtering-agent"].allowPrivateIPAddress = true'
[ "$ALLOW_META_IP_ADDRESS" = "true" ] && \
  jq_set '.services.CoAuthoring["request-filtering-agent"].allowMetaIPAddress = true'

# Browser local network access for plugins (opt-in, Chromium only)
[ "$ALLOW_LOCAL_NETWORK_ACCESS_IFRAMES" = "true" ] && \
  jq_set '.security.allowLocalNetworkAccessIframes = true'

# Periodic assembly of open documents. Unset leaves the server default alone.
[ -n "$AUTO_ASSEMBLY_ENABLED" ] && \
  jq_set '.services.CoAuthoring.autoAssembly.enable = ($autoAssemblyEnabled == "true")'
[ -n "$AUTO_ASSEMBLY_INTERVAL" ] && \
  jq_set '.services.CoAuthoring.autoAssembly.interval = $autoAssemblyInterval'

# Upload size limit
jq_set '.services.CoAuthoring.server.limits_tempfile_upload = ($maxFileSize | tonumber? // $maxFileSize)'

# Metrics (statsd)
if [ "$METRICS_ENABLED" = "true" ]; then
  jq_set '.statsd.useMetrics = true'
  jq_set '.statsd.host       = $metricsHost'
  jq_set '.statsd.port       = ($metricsPort | tonumber? // $metricsPort)'
  jq_set '.statsd.prefix     = $metricsPrefix'
fi

# FileConverter limits (max upload/conversion size).
# Both are optional overrides; when unset the built-in default.json values apply.
# maxDownloadBytes: max size in bytes of the file the converter will download.
if [ -n "${FILECONVERTER_MAX_DOWNLOAD_BYTES:-}" ]; then
  case "$FILECONVERTER_MAX_DOWNLOAD_BYTES" in
    ''|*[!0-9]*) >&2 echo "WARN: FILECONVERTER_MAX_DOWNLOAD_BYTES is not a plain byte count, ignoring" ;;
    *) jq_set '.FileConverter.converter.maxDownloadBytes = ($maxDownloadBytes | tonumber)' ;;
  esac
fi
# inputLimits: max *uncompressed* size of the office file's zip (e.g. "500MB").
# Replaces the whole inputLimits array (node-config replaces arrays, not merges).
if [ -n "${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-}" ]; then
  jq_set '.FileConverter.converter.inputLimits = [
    { "type": "docx;dotx;docm;dotm",           "zip": { "uncompressed": $inputLimitUncompressed, "template": "*.xml" } },
    { "type": "xlsx;xltx;xlsm;xltm",           "zip": { "uncompressed": $inputLimitUncompressed, "template": "*.xml" } },
    { "type": "pptx;ppsx;potx;pptm;ppsm;potm", "zip": { "uncompressed": $inputLimitUncompressed, "template": "*.xml" } },
    { "type": "vsdx;vstx;vssx;vsdm;vstm;vssm", "zip": { "uncompressed": $inputLimitUncompressed, "template": "*.xml" } }
  ]'
fi

# Construct the AMQP URI value (may be unused if AMQP_HOST=localhost and AMQP_URI unset).
# AMQP_VHOST is a vhost name (e.g. "myvhost"); normalize to a leading slash before
# appending to the URI so values without it still produce a valid amqp:// URI.
AMQP_VHOST_PATH="${AMQP_VHOST:-/}"
case "$AMQP_VHOST_PATH" in
  /*) ;;
  *) AMQP_VHOST_PATH="/${AMQP_VHOST_PATH}" ;;
esac
AMQP_URI_VALUE="${AMQP_URI:-amqp://${AMQP_USER:-guest}:${AMQP_PWD:-guest}@${AMQP_HOST}:${AMQP_PORT}${AMQP_VHOST_PATH}}"

EO_JQ_JWT_SECRET="$JWT_SECRET" \
EO_JQ_JWT_SECRET_INBOX="$JWT_SECRET_INBOX" \
EO_JQ_JWT_SECRET_OUTBOX="$JWT_SECRET_OUTBOX" \
EO_JQ_DB_PASS="${DB_PWD:-}" \
EO_JQ_AMQP_URI="$AMQP_URI_VALUE" \
EO_JQ_WOPI_PRIV="$WOPI_PRIVATE_KEY_DATA" \
EO_JQ_SECURE_LINK_SECRET="$SECURE_LINK_SECRET" \
EO_JQ_AUTO_ASSEMBLY_ENABLED="$AUTO_ASSEMBLY_ENABLED" \
EO_JQ_AUTO_ASSEMBLY_INTERVAL="$AUTO_ASSEMBLY_INTERVAL" \
jq \
  --arg jwtEnabled       "$JWT_ENABLED" \
  --arg jwtEnabledInbox  "$JWT_ENABLED_INBOX" \
  --arg jwtEnabledOutbox "$JWT_ENABLED_OUTBOX" \
  --arg jwtInBody        "$JWT_IN_BODY" \
  --arg jwtHeaderInbox   "$JWT_HEADER_INBOX" \
  --arg jwtHeaderOutbox  "$JWT_HEADER_OUTBOX" \
  --arg dbType           "$DB_TYPE" \
  --arg dbHost           "$DB_HOST" \
  --arg dbPort           "$DB_PORT" \
  --arg dbName           "$DB_NAME" \
  --arg dbUser           "$DB_USER" \
  --arg wopiEnabled      "$WOPI_ENABLED" \
  --arg wopiPub          "$WOPI_PUBLIC_KEY_DATA" \
  --arg wopiMod          "$WOPI_MODULUS" \
  --arg wopiExp          "${WOPI_EXPONENT:-65537}" \
  --arg metricsHost      "$METRICS_HOST" \
  --arg metricsPort      "$METRICS_PORT" \
  --arg metricsPrefix    "$METRICS_PREFIX" \
  --arg maxFileSize      "$MAX_FILE_SIZE" \
  --arg maxDownloadBytes       "${FILECONVERTER_MAX_DOWNLOAD_BYTES:-}" \
  --arg inputLimitUncompressed "${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-}" \
  "$jq_filter" \
  "$CONFIG_FILE" > "${CONFIG_FILE}.tmp"
mv "${CONFIG_FILE}.tmp" "$CONFIG_FILE"
# The services read this file as ds (documentserver-update-securelink.sh used to do this).
chown ds:ds "$CONFIG_FILE" 2>/dev/null || true

# Allow the standalone configuration generation to be tested without starting
# bundled services. This is intentionally limited to the generated config.
if [ "${ENTRYPOINT_CONFIG_ONLY:-false}" = "true" ]; then
  if [ -n "${ENTRYPOINT_CONFIG_ONLY_OUTPUT:-}" ]; then
    (umask 077; set -C; printf '%s\n' "$NODE_CONFIG" > "$ENTRYPOINT_CONFIG_ONLY_OUTPUT")
  else
    echo 'ENTRYPOINT_CONFIG_ONLY: configuration generated but not saved;' \
      'set ENTRYPOINT_CONFIG_ONLY_OUTPUT to a new file path to keep it.' >&2
  fi
  exit 0
fi

# --------------------------------------------------------------------
# log4js level
# --------------------------------------------------------------------
if [ -n "${DS_LOG_LEVEL:-}" ] && [ -f "$LOG4JS_CONFIG" ]; then
  jq --arg lvl "$DS_LOG_LEVEL" '.categories.default.level = $lvl' \
    "$LOG4JS_CONFIG" > "${LOG4JS_CONFIG}.tmp"
  mv "${LOG4JS_CONFIG}.tmp" "$LOG4JS_CONFIG"
fi

# The log folder belongs to root before anything here opens a file in it.
root_own_log_dirs
ensure_log_dirs "$SUPERVISOR_CONF_DIR"

# --------------------------------------------------------------------
# nginx tuning + SSL
# --------------------------------------------------------------------
if [ -f "$NGINX_CONFIG_PATH" ]; then
  sed -i "s/^worker_processes.*/worker_processes ${NGINX_WORKER_PROCESSES};/" "$NGINX_CONFIG_PATH"
  if [ -n "${NGINX_WORKER_CONNECTIONS:-}" ]; then
    sed -i "s/worker_connections[[:space:]]\+[0-9]\+;/worker_connections ${NGINX_WORKER_CONNECTIONS};/" "$NGINX_CONFIG_PATH"
  fi
  if [ "$NGINX_ACCESS_LOG" = "true" ]; then
    mkdir -p "$EO_LOG"
    touch "${EO_LOG}/nginx.access.log"
    sed -ri "s|^\s*access_log\b.*;|access_log ${EO_LOG}/nginx.access.log;|" "$NGINX_CONFIG_PATH"
  else
    sed -ri "s|^\s*access_log\b.*;|access_log off;|" "$NGINX_CONFIG_PATH"
  fi
fi

if [ -f "$NGINX_DS_COMMON_CONF" ]; then
  sed -i "s/client_max_body_size[[:space:]]\+[^;]\+;/client_max_body_size ${NGINX_CLIENT_MAX_BODY_SIZE};/" "$NGINX_DS_COMMON_CONF"
fi

if [ -n "${SSL_CERTIFICATE_PATH:-}" ] && [ -n "${SSL_KEY_PATH:-}" ] \
   && [ -f "$SSL_CERTIFICATE_PATH" ] && [ -f "$SSL_KEY_PATH" ] \
   && [ -f "$NGINX_DS_SSL_TMPL" ]; then
  cp -f "$NGINX_DS_SSL_TMPL" "$NGINX_DS_CONF"
  sed -i "s,{{SSL_CERTIFICATE_PATH}},${SSL_CERTIFICATE_PATH}," "$NGINX_DS_CONF"
  sed -i "s,{{SSL_KEY_PATH}},${SSL_KEY_PATH}," "$NGINX_DS_CONF"
  sed -i "s,ssl_verify_client [^;]*;,ssl_verify_client ${SSL_VERIFY_CLIENT};," "$NGINX_DS_CONF"
  if [ -n "${SSL_DHPARAM_PATH:-}" ] && [ -r "$SSL_DHPARAM_PATH" ]; then
    sed -i "s,\(#* *\)\?\(ssl_dhparam \).*\(;\)$,\2${SSL_DHPARAM_PATH}\3," "$NGINX_DS_CONF"
  else
    sed -i "/ssl_dhparam/d" "$NGINX_DS_CONF"
  fi
  if [ "$ONLYOFFICE_HTTPS_HSTS_ENABLED" = "true" ]; then
    sed -i "s,\(max-age=\)[0-9]*\(;\)$,\1${ONLYOFFICE_HTTPS_HSTS_MAXAGE}\2," "$NGINX_DS_CONF"
  else
    sed -i "/max-age=/d" "$NGINX_DS_CONF"
  fi
  echo "SSL enabled with cert=${SSL_CERTIFICATE_PATH}"
fi

# Strip IPv6 listen directives if the kernel has no IPv6 support
if [ ! -f /proc/net/if_inet6 ] && [ -f "$NGINX_DS_CONF" ]; then
  sed -i '/listen[[:space:]]\+\[::[0-9]*\].\+/d' "$NGINX_DS_CONF"
fi

# Give nginx the secret of the signed links; $CONFIG_FILE got it above.
# documentserver-update-securelink.sh is not used here because it takes the
# secret as an argument. sed reads its script from stdin for the same reason
# (printf is a shell builtin, so the secret is in no argument list).
if [ -f "$NGINX_DS_CONF" ]; then
  printf '%s\n' "s,\(set \+\$secure_link_secret\).*,\1 ${SECURE_LINK_SECRET};," \
    | sed -i -f /dev/stdin "$NGINX_DS_CONF" || true
fi

# --------------------------------------------------------------------
# Supervisor program toggles
# --------------------------------------------------------------------
enable_supervisor_program() {
  conf="${SUPERVISOR_CONF_DIR}/$1.conf"
  [ -f "$conf" ] && sed -i 's/^autostart=false$/autostart=true/' "$conf"
}

[ "$ADMINPANEL_ENABLED" = "true" ] && enable_supervisor_program ds-adminpanel
[ "$EXAMPLE_ENABLED"    = "true" ] && enable_supervisor_program ds-example
[ "$METRICS_ENABLED" = "true" ]              && enable_supervisor_program ds-metrics

# --------------------------------------------------------------------
# Example app local.json.
#
# Written whenever the example is installed, NOT only when EXAMPLE_ENABLED
# is true: the example can also be started later via
# `supervisorctl start example`, and it must then share the document
# server's JWT settings. Otherwise it keeps the independently generated
# secret from package install and every token fails with "invalid
# signature" (#395). token.enable follows JWT_ENABLED so that
# JWT_ENABLED=false also disables signing in the example.
# --------------------------------------------------------------------
if [ -d "$EXAMPLE_CONF_DIR" ]; then
  EO_JQ_JWT_SECRET="$JWT_SECRET" jq -n \
    --arg header      "$JWT_HEADER" \
    --arg jwtEnabled  "$JWT_ENABLED" \
    --arg maxFileSize "$MAX_FILE_SIZE" \
    '{
      "server": {
        "siteUrl": "/",
        "exampleUrl": "http://localhost/example/",
        "maxFileSize": ($maxFileSize | tonumber? // $maxFileSize),
        "token": {
          "enable": ($jwtEnabled == "true"),
          "secret": $ENV.EO_JQ_JWT_SECRET,
          "authorizationHeader": $header
        }
      }
    }' > "${EXAMPLE_LOCAL}.tmp"
  mv "${EXAMPLE_LOCAL}.tmp" "$EXAMPLE_LOCAL"
fi

# --------------------------------------------------------------------
# Welcome page rewrite (preserved from previous entrypoint).
# --------------------------------------------------------------------
update_welcome_page() {
  WELCOME_PAGE="${EO_ROOT}-example/welcome/docker.html"
  EXAMPLE_DISABLED_PAGE="${EO_ROOT}-example/welcome/example-disabled.html"
  ADMIN_DISABLED_PAGE="${EO_ROOT}-example/welcome/admin-disabled.html"

  sed 's/linux/docker/' -i /etc/nginx/includes/ds-example.conf

  [ -f "$EXAMPLE_DISABLED_PAGE" ] && \
    sed -i 's|sudo systemctl start ds-example|sudo docker exec $(sudo docker ps -q) supervisorctl start example|g' \
        "$EXAMPLE_DISABLED_PAGE"

  [ -f "$ADMIN_DISABLED_PAGE" ] && \
    sed -i 's|sudo systemctl start ds-adminpanel|sudo docker exec $(sudo docker ps -q) supervisorctl start adminpanel|g' \
        "$ADMIN_DISABLED_PAGE"

  if [ -e "$WELCOME_PAGE" ]; then
    DOCKER_CONTAINER_ID=$(basename "$(cat /proc/1/cpuset 2>/dev/null)")
    if [ "${#DOCKER_CONTAINER_ID}" -lt 12 ]; then
      DOCKER_CONTAINER_ID=$(hostname)
    fi
    if [ "${#DOCKER_CONTAINER_ID}" -ge 12 ]; then
      if command -v docker > /dev/null 2>&1; then
        DOCKER_CONTAINER_NAME=$(docker inspect --format="{{.Name}}" "$DOCKER_CONTAINER_ID" | sed 's|^/||')
        sed -i "s|\$(sudo docker ps -q)|${DOCKER_CONTAINER_NAME}|g" \
            "$WELCOME_PAGE" "$EXAMPLE_DISABLED_PAGE"
      else
        DOCKER_CONTAINER_SHORT=$(echo "$DOCKER_CONTAINER_ID" | cut -c1-12)
        sed -i "s|\$(sudo docker ps -q)|${DOCKER_CONTAINER_SHORT}|g" \
            "$WELCOME_PAGE" "$EXAMPLE_DISABLED_PAGE"
      fi
    fi
  fi
}
update_welcome_page

# Symlink /config -> ${EO_CONF} for tools that expect it
ln -sf ${EO_CONF} /config 2>/dev/null || true

# Ensure api.js template (required by documentserver-flush-cache.sh)
API_TPL="${EO_ROOT}/web-apps/apps/api/documents/api.js.tpl"
if [ ! -f "$API_TPL" ] && [ -f "${EO_ROOT}/web-apps/apps/api/documents/api.js" ]; then
  cp "${EO_ROOT}/web-apps/apps/api/documents/api.js" "$API_TPL"
fi

# --------------------------------------------------------------------
# Repair ownership of persisted state before the services touch it.
#
# The service accounts used to get their UIDs allocated dynamically by the
# package installs, which made them a function of package order: dropping
# Recommends in v9.3.3 removed dbus's `messagebus` account from that layer
# and slid postgres from 103 to 102. A Postgres volume written by v9.3.2
# then had its datadir owned by a UID that resolves to `rabbitmq` in the
# new image, postgresql-common refused to start on the mismatch, the
# entrypoint died under `set -e` before nginx, and a restart policy turned
# that into a loop reporting nothing but the ownership line (#314).
#
# The UIDs are pinned in the Dockerfile now, so this cannot recur, but
# volumes written before that still carry the old ones and a bind mount can
# arrive owned by anything. That includes $EO_LIB, where the converter
# creates App_Data, which is commonly mounted alongside $DATA_DIR (#335).
# Chown only what is actually mismatched, since the data directories can be
# large.
# --------------------------------------------------------------------
ensure_owner() {
  owner="$1"
  shift
  uid="$(id -u "$owner" 2>/dev/null)" || return 0
  gid="$(id -g "$owner" 2>/dev/null)" || return 0

  for dir in "$@"; do
    [ -d "$dir" ] || continue
    current="$(stat -c '%u:%g' "$dir" 2>/dev/null)" || continue
    [ "$current" = "${uid}:${gid}" ] && continue

    echo "Repairing ownership of ${dir}: ${current} -> ${uid}:${gid} (${owner})"
    chown -R "${uid}:${gid}" "$dir" \
      || echo "WARNING: could not chown ${dir}; ${owner} may fail to start." >&2
  done
}

[ "$DB_HOST"   = "localhost" ] && ensure_owner postgres /var/lib/postgresql
[ "$AMQP_HOST" = "localhost" ] && [ -z "${AMQP_URI:-}" ] && ensure_owner rabbitmq /var/lib/rabbitmq
ensure_owner ds "$DATA_DIR" "$EO_LIB"

# $DATA_DIR holds the persisted secrets and the repair above is recursive, so
# put the owner back: on a fresh install $PRIVATE_DIR and the WOPI keypair are
# root-owned and only this script reads them. The services never open these
# files; they get the values from $CONFIG_FILE, which this script fills.
[ -d "$PRIVATE_DIR" ] && chown -R root "$PRIVATE_DIR"
chown root "$WOPI_PRIVATE_KEY" "$WOPI_PUBLIC_KEY" 2>/dev/null || true

# --------------------------------------------------------------------
# Start bundled services only when the corresponding host points at
# localhost. When an external host is configured, we already waited
# for it above.
# --------------------------------------------------------------------
[ "$DB_HOST"            = "localhost" ] && service postgresql start

# --------------------------------------------------------------------
# Apply Postgres schema on first boot (idempotent).
#
# The .deb postinst applies createdb.sql at *image build* time, so the
# bundled cluster already has the schema. This step exists for the cases
# build-time application can't cover: an external DB_HOST, or a fresh
# volume mounted over the Postgres datadir — either leaves docservice
# failing with `DB table "task_result" does not exist` and never binding
# to :8000, so nginx serves 502 on /healthcheck.
#
# Runs here, right after Postgres starts and before nginx, so the 502
# window is as small as possible.
#
# A failure here is not fatal to boot (see the `||` at the call site
# below) — the container still starts, just possibly 502ing until the
# schema is applied out of band, rather than being taken down by set -e.
# --------------------------------------------------------------------
ensure_db_schema() {
  schema_file="${EO_ROOT}/server/schema/postgresql/createdb.sql"
  [ -f "$schema_file" ] || return 0

  # DB_PWD is usually unset: the jq rewrite above only touches
  # sql.dbPass when DB_PWD is non-empty (see :200), so in the default
  # (stock-image) configuration the real password is whatever postinst
  # baked into $CONFIG_FILE at build time. Fall back to reading it from
  # there rather than authenticating with an empty password.
  db_pwd="${DB_PWD:-$(jq -r '.services.CoAuthoring.sql.dbPass // empty' "$CONFIG_FILE" 2>/dev/null || true)}"

  db_psql() {
    PGPASSWORD="$db_pwd" psql -w \
      -v ON_ERROR_STOP=1 \
      -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" "$@"
  }

  tries=0
  until db_psql -tAc 'SELECT 1' >/dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -gt 60 ]; then
      echo "ERROR: could not connect to Postgres at ${DB_HOST}:${DB_PORT} as ${DB_USER}/${DB_NAME} after 60s" >&2
      # Re-run once unsuppressed so psql's own message (auth failure vs.
      # unreachable host) reaches the log instead of our generic one.
      db_psql -tAc 'SELECT 1' >&2 || true
      unset -f db_psql
      return 1
    fi
    sleep 1
  done

  # Probe a table that createdb.sql creates. Skip if already populated.
  if [ "$(db_psql -tAc "SELECT to_regclass('public.task_result') IS NOT NULL" 2>/dev/null)" = "t" ]; then
    echo "Postgres schema already present, skipping."
    unset -f db_psql
    return 0
  fi

  echo "Applying Postgres schema from ${schema_file}..."
  db_psql -f "$schema_file"
  rc=$?
  unset -f db_psql
  return "$rc"
}
ensure_db_schema || echo "WARNING: Postgres schema bootstrap failed; docservice may 502 until it is applied." >&2

# --------------------------------------------------------------------
# Start the bundled RabbitMQ.
#
# Deliberately not `service rabbitmq-server start`: that init script goes
# through `start-stop-daemon --background`, which wedges for many minutes on
# hosts whose Docker daemon hands containers a huge RLIMIT_NOFILE (some
# distro-packaged daemons default it to 1073741816). The entrypoint then never
# reaches nginx/supervisord and the container looks hung with no diagnostic
# (#326). A direct detached start is unaffected, and pairing it with an
# explicit readiness wait means a real startup failure is reported here
# instead of surfacing later as unexplained 502s from docservice.
#
# Not fatal to boot, like the schema bootstrap above: the container stays up
# and inspectable, and /healthcheck fails until AMQP is reachable.
# --------------------------------------------------------------------
start_rabbitmq() {
  echo "Starting RabbitMQ Messaging Server rabbitmq-server"
  runuser -u rabbitmq -- rabbitmq-server -detached || return 1

  # `-detached` returns before the node registers with epmd, and until it does
  # await_startup fails outright instead of waiting, so poll it.
  deadline=$(( $(date +%s) + AMQP_START_TIMEOUT ))
  until runuser -u rabbitmq -- rabbitmqctl -q await_startup --timeout 5 >/dev/null 2>&1; do
    if [ "$(date +%s)" -ge "$deadline" ]; then
      # Re-run unsuppressed so rabbitmqctl's own diagnostics reach the log.
      runuser -u rabbitmq -- rabbitmqctl await_startup --timeout 5 >&2 || true
      return 1
    fi
    sleep 1
  done
  echo "   ...done."
}

if [ "$AMQP_HOST" = "localhost" ] && [ -z "${AMQP_URI:-}" ]; then
  start_rabbitmq \
    || echo "ERROR: RabbitMQ did not become ready within ${AMQP_START_TIMEOUT}s; docservice will fail to connect." >&2
fi
[ "$REDIS_SERVER_HOST"  = "localhost" ] && [ "$REDIS_TOPOLOGY_CONFIGURED" != true ] && service redis-server start
service nginx start

# --------------------------------------------------------------------
# Microsoft core fonts, opt-in via ACCEPT_MSCOREFONTS_EULA.
#
# The image ships ttf-mscorefonts-installer but not the fonts it
# downloads. Accepting the Microsoft EULA at image build time would bind
# every admin who pulls the image to a license they never saw, and the
# EULA does not allow redistributing the fonts in a published image, so
# acceptance is per container: with the flag set, this start accepts it
# on the operator's behalf and downloads the fonts, which the AllFonts
# generation below picks up in the same boot.
#
# Ubuntu's package does not download the fonts in its postinst, so
# dpkg-reconfigure installs nothing. update-notifier's downloader does
# the download, and it exits 0 even when that fails, so success is
# checked on the font file itself.
#
# A failed download is not fatal to boot: the server still starts and
# documents fall back to substitute fonts, as without the flag.
# --------------------------------------------------------------------
if [ "$ACCEPT_MSCOREFONTS_EULA" = "true" ]; then
  MSTT_FONTS_DIR=/usr/share/fonts/truetype/msttcorefonts
  if [ ! -f "$MSTT_FONTS_DIR/Arial.ttf" ]; then
    echo "ACCEPT_MSCOREFONTS_EULA=true: downloading Microsoft core fonts..."
    echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" |
      debconf-set-selections &&
      /usr/lib/update-notifier/package-data-downloader || true
    if [ -f "$MSTT_FONTS_DIR/Arial.ttf" ]; then
      rm -f "$MSTT_FONTS_DIR/README"
    else
      echo "WARNING: Microsoft core fonts could not be installed; documents will fall back to substitute fonts." >&2
    fi
  fi
fi

# --------------------------------------------------------------------
# Fonts + plugins (background where appropriate).
# --------------------------------------------------------------------
# The image already ships AllFonts.js, themes and the JS cache generated at
# build time, with a cache tag pinned to the build. Regenerate only when the
# font inputs changed (custom fonts mounted under ../Data/custom-fonts, extra
# system fonts): generate-allfonts then rotates the cache tag, which is what we want
# because the fonts served to browsers changed. Regenerating unconditionally
# cost ~27 s per start and rotated the tag on every restart, forcing every
# returning user to re-download the whole editor.
# Delete ${EO_ROOT}/.fonts-fingerprint to force a regeneration.
FONTS_FINGERPRINT_FILE="${EO_ROOT}/.fonts-fingerprint"
if [ "$GENERATE_FONTS" = "true" ] && command -v /usr/bin/documentserver-generate-allfonts.sh >/dev/null 2>&1; then
  fonts_fp_now="$(fonts_fingerprint "$EO_ROOT")"
  if [ "$fonts_fp_now" != "$(cat "$FONTS_FINGERPRINT_FILE" 2>/dev/null)" ]; then
    echo "[fonts] Font inputs changed; regenerating AllFonts.js, themes and JS cache"
    /usr/bin/documentserver-generate-allfonts.sh \
      && echo "$fonts_fp_now" > "$FONTS_FINGERPRINT_FILE"
  fi
fi

# The image ships the bundled plugins. Store updates are opt-in, PLUGINS_INSTALL
# adds plugins by store name, .plugin URL or path. Both need the plugin store.
PLUGIN_LIST="${EO_ROOT}/sdkjs-plugins/plugin-list-default.json"
if [ "$PLUGINS_ENABLED" = "true" ] && command -v documentserver-pluginsmanager.sh >/dev/null 2>&1 \
   && { { [ "$PLUGINS_UPDATE_ON_START" = "true" ] && [ -f "$PLUGIN_LIST" ]; } || [ -n "$PLUGINS_INSTALL" ]; }; then
  # One run after the other: pluginsmanager unpacks into a fixed temporary directory
  (
    if [ "$PLUGINS_UPDATE_ON_START" = "true" ] && [ -f "$PLUGIN_LIST" ]; then
      documentserver-pluginsmanager.sh -r false --update="$PLUGIN_LIST" >/dev/null
    fi
    if [ -n "$PLUGINS_INSTALL" ]; then
      documentserver-pluginsmanager.sh -r false --install="$PLUGINS_INSTALL" >/dev/null
    fi
    # The start no longer rotates the cache tag by itself: do it when plugin files may have changed.
    documentserver-flush-cache.sh >/dev/null 2>&1 || true
    echo "[pluginsmanager] Plugins initialization finished"
  ) &
fi

# --------------------------------------------------------------------
# Final messages and hand-off to supervisord.
# --------------------------------------------------------------------
[ -n "$JWT_MESSAGE" ] && echo "$JWT_MESSAGE"

# --------------------------------------------------------------------
# Graceful shutdown.
#
# Docker sends SIGTERM to PID 1 (tini), which forwards it to this script.
# While supervisord is still running, ask docservice to drain every open
# document by calling /internal/cluster/inactive directly (the same call the
# legacy image's documentserver-prepare4shutdown.sh makes, but checked: curl
# returns non-zero on connection or HTTP errors instead of always exiting 0).
# Only then stop supervisord and the bundled services started directly by this
# script. The server waits at least 30 s and up to the conversion timeout for
# pending saves, so the container's stop timeout has to cover it (for example
# `docker stop -t 120` or `stop_grace_period`); with the default 10 s Docker
# kills the container before the drain finishes.
# --------------------------------------------------------------------
SHUTDOWN_REQUESTED=0
SUPERVISOR_PID=""

on_shutdown_signal() {
  SHUTDOWN_REQUESTED=1
}

drain_open_documents() {
  echo "Stopping: preparing the document server for shutdown..."
  if ! curl -fsS -X PUT -o /dev/null http://localhost:8000/internal/cluster/inactive; then
    echo "WARNING: document server drain failed; stopping anyway." >&2
  fi
}

stop_supervisord() {
  if [ -n "$SUPERVISOR_PID" ] && kill -0 "$SUPERVISOR_PID" 2>/dev/null; then
    kill -TERM "$SUPERVISOR_PID" 2>/dev/null || true
    wait "$SUPERVISOR_PID" 2>/dev/null || true
  fi
}

stop_bundled_services() {
  # These are started directly, not through supervisord; give them a chance to
  # close their data files instead of being killed when PID 1 exits.
  if [ "$DB_HOST" = "localhost" ]; then
    service postgresql stop >/dev/null 2>&1 || true
  fi
  if [ "$REDIS_SERVER_HOST" = "localhost" ] && [ "$REDIS_TOPOLOGY_CONFIGURED" != true ]; then
    service redis-server stop >/dev/null 2>&1 || true
  fi
  service nginx stop >/dev/null 2>&1 || true
}

trap 'on_shutdown_signal' TERM INT

# Hand off to supervisord under tini (tini is PID 1 in the image and reaps
# orphaned children of the bundled daemons). Keep this shell around as the
# signal handler for the drain: run supervisord in the background and wait for
# it, instead of exec'ing it.
/usr/bin/supervisord &
SUPERVISOR_PID=$!

status=0
while :; do
  # A signal may arrive before wait starts; handle it on the next check too.
  [ "$SHUTDOWN_REQUESTED" = 1 ] && break
  wait "$SUPERVISOR_PID" || status=$?
  [ "$SHUTDOWN_REQUESTED" = 1 ] && break
  # supervisord exited on its own (not a container stop).
  exit "$status"
done

drain_open_documents
stop_supervisord
stop_bundled_services
exit 0
