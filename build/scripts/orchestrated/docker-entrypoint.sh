#!/usr/bin/env bash
# SPDX-FileCopyrightText: Euro-Office contributors
# Modified by Euro-Office contributors, see MODIFICATIONS.txt

set -e

# --------------------------------------------------------------------
# Service mode (first positional argument)
# Supported modes:
#   - docservice
#   - converter
#   - adminpanel
# --------------------------------------------------------------------
MODE="${1:-docservice}"
shift || true

case "$MODE" in
  docservice|converter|adminpanel)
    ;;
  *)
    echo "Unknown mode: $MODE (use: docservice|converter|adminpanel)" >&2
    exit 2
    ;;
esac

if [[ -n ${LOG_LEVEL} ]]; then
  sed 's/\(^.\+"level":\s*"\).\+\(".*$\)/\1'$LOG_LEVEL'\2/g' -i /etc/$COMPANY_NAME/documentserver/log4js/production.json
fi

if [[ -n ${LOG_TYPE} ]]; then
  log_layout=$LOG_TYPE
  [[ $LOG_TYPE == pattern ]] && log_layout=patternWithTokens
  sed -Ei 's/("type":[[:space:]]*")pattern(WithTokens)?"/\1'"$log_layout"'"/' \
    "/etc/$COMPANY_NAME/documentserver/log4js/production.json"
fi

if [[ -n ${LOG_PATTERN} ]]; then
  sed "s/\(\"pattern\"\:\).*/\1 \"$LOG_PATTERN\"/" -i /etc/$COMPANY_NAME/documentserver/log4js/production.json
fi

ACTIVEMQ_TRANSPORT=""
case $AMQP_PROTO in
  amqps | amqp+ssl)
    ACTIVEMQ_TRANSPORT="tls"
    ;;
  *)
    ACTIVEMQ_TRANSPORT="tcp"
    ;;
esac

# --------------------------------------------------------------------
# Normalize boolean env vars. They end up raw inside NODE_CONFIG, where
# anything but true/false is invalid JSON. The Redis topology helper below
# relies on these functions for its TLS flags.
# --------------------------------------------------------------------
BOOL_HELPER="${BOOL_HELPER:-$(dirname "$0")/../lib/bool.sh}"
[ -r "$BOOL_HELPER" ] || BOOL_HELPER=/usr/local/lib/euro-office/bool.sh
. "$BOOL_HELPER"
require_bool JWT_ENABLED JWT_ENABLED_INBOX JWT_ENABLED_OUTBOX
normalize_bool JWT_IN_BODY METRICS_ENABLED WOPI_ENABLED ALLOW_PRIVATE_IP_ADDRESS ALLOW_META_IP_ADDRESS

# --------------------------------------------------------------------
# Redis
#
# Environment values override the same settings in local.json, which
# node-config loads from NODE_CONFIG_DIR (Helm extraConf mounts it there).
# --------------------------------------------------------------------
REDIS_TOPOLOGY_HELPER="${REDIS_TOPOLOGY_HELPER:-$(dirname "$0")/../redis-topology.sh}"
[ -r "$REDIS_TOPOLOGY_HELPER" ] || REDIS_TOPOLOGY_HELPER=/usr/local/lib/euro-office/redis-topology.sh
. "$REDIS_TOPOLOGY_HELPER"
REDIS_LOCAL_CONFIG="${NODE_CONFIG_DIR:-/etc/$COMPANY_NAME/documentserver}/local.json"
NODE_CONFIG_OVERRIDE="${NODE_CONFIG:-}"
[ -n "$NODE_CONFIG_OVERRIDE" ] || NODE_CONFIG_OVERRIDE='{}'
# A credentials or group override must not turn the Redis data host into a Sentinel.
sentinel_name=
if [[ -z "${REDIS_SENTINEL_NODES:-}" ]] && sentinel_name=$(
  { printf '%s\n' "$NODE_CONFIG_OVERRIDE"; redis_config_file_json "$REDIS_LOCAL_CONFIG" 2>/dev/null; } |
    jq -ers "$REDIS_EFFECTIVE_JQ_DEFS"'
      (.[1] * .[0] | redis_of | .optionsSentinel) |
      select(.sentinelRootNodes | arrays | length > 0) | .name // ""
    ' 2>/dev/null
); then
  REDIS_SENTINEL_LOCAL_FALLBACK=false
  REDIS_SENTINEL_IN_CONFIG=true
fi
sentinel_group="${REDIS_SENTINEL_GROUP_NAME:-${sentinel_name:-mymaster}}"
redis_topology_init
REDIS_SENTINEL_OPTIONS=null
if [[ "$REDIS_SENTINEL_REQUESTED" == true ]]; then
  REDIS_SENTINEL_OPTIONS=$(redis_build_sentinel_options \
    "$sentinel_group" "$REDIS_SENTINEL_NODES_JSON" \
    "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PWD:-}" "${REDIS_SERVER_DB_NUM:-}" \
    "$REDIS_SENTINEL_USER" "$REDIS_SENTINEL_PASS")
fi
REDIS_CLUSTER_OPTIONS=null
if [[ -n "${REDIS_CLUSTER_NODES:-}" ]]; then
  REDIS_CLUSTER_OPTIONS=$(redis_build_cluster_options "$REDIS_CLUSTER_NODES_JSON" \
    "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PWD:-}")
fi
REDIS_OPTIONS=$(redis_build_base_options \
  "${REDIS_SERVER_USER:-}" "${REDIS_SERVER_PWD:-}" "${REDIS_SERVER_DB_NUM:-}")
REDIS_SECTION=$(printf '%s\n%s\n%s\n' "$REDIS_OPTIONS" "$REDIS_SENTINEL_OPTIONS" "$REDIS_CLUSTER_OPTIONS" |
  redis_build_section "${REDIS_SERVER_HOST:-${REDIST_SERVER_HOST:-localhost}}" \
    "${REDIS_SERVER_PORT:-${REDIST_SERVER_PORT:-6379}}" "${REDIS_CONNECTOR_NAME:-redis}")
unset REDIS_OPTIONS REDIS_SENTINEL_OPTIONS REDIS_CLUSTER_OPTIONS

# --------------------------------------------------------------------
# Editor-data storage
#
# The server package defaults to editorDataMemory. Keep the storage keys out
# of NODE_CONFIG unless an operator explicitly selects a backend, so the
# orchestrated image preserves that default. Values become module names in
# DocService and must therefore be plain basenames rather than paths or JSON.
# --------------------------------------------------------------------
EDITOR_STORAGE_CONFIG=""
for storage_var in EDITOR_DATA_STORAGE EDITOR_STAT_STORAGE; do
  storage_value="${!storage_var:-}"
  if [[ -n "$storage_value" && ! "$storage_value" =~ ^[A-Za-z0-9_-]+$ ]]; then
    echo "$storage_var must be a plain module name (letters, digits, '_' or '-')." >&2
    exit 1
  fi
done

if [[ -n "${EDITOR_DATA_STORAGE:-}" || -n "${EDITOR_STAT_STORAGE:-}" ]]; then
  # An omitted statistics backend follows the editor-data backend.
  EDITOR_STAT_STORAGE_EFFECTIVE="${EDITOR_STAT_STORAGE:-${EDITOR_DATA_STORAGE:-}}"
  EDITOR_STORAGE_CONFIG='"server": {'
  if [[ -n "${EDITOR_DATA_STORAGE:-}" ]]; then
    EDITOR_STORAGE_CONFIG+='"editorDataStorage": "'"$EDITOR_DATA_STORAGE"'"'
  fi
  if [[ -n "$EDITOR_STAT_STORAGE_EFFECTIVE" ]]; then
    [[ "$EDITOR_STORAGE_CONFIG" == *'"editorDataStorage"'* ]] && EDITOR_STORAGE_CONFIG+=', '
    EDITOR_STORAGE_CONFIG+='"editorStatStorage": "'"$EDITOR_STAT_STORAGE_EFFECTIVE"'"'
  fi
  EDITOR_STORAGE_CONFIG+='},'
fi

# --------------------------------------------------------------------
# JWT
#
# docservice, converter and adminpanel run as separate containers here and
# must all sign with the same secret, so there is nothing safe to fall back
# to: a per-container random value (as the standalone entrypoint generates)
# would break signing between them, and a baked-in literal would be public
# in this repository. Require the operator to supply one while JWT is on.
# --------------------------------------------------------------------
JWT_ENABLED="${JWT_ENABLED:-true}"

if [[ "${JWT_ENABLED}" == "true" && -z "${JWT_SECRET:-}" ]]; then
  echo "JWT is enabled but JWT_SECRET is not set." >&2
  echo "Set JWT_SECRET to at least 32 characters, or set JWT_ENABLED=false to turn JWT off." >&2
  echo "JWT_SECRET_INBOX/JWT_SECRET_OUTBOX only override individual directions and do not replace it." >&2
  exit 1
fi

if [[ -n "${JWT_SECRET:-}" && ${#JWT_SECRET} -lt 32 ]]; then
  echo "Warning: JWT_SECRET is ${#JWT_SECRET} characters; clients such as the EuroOffice connector require at least 32 and will refuse to connect." >&2
fi

# --------------------------------------------------------------------
# NODE_CONFIG (exported for Docs services)
# --------------------------------------------------------------------
export NODE_CONFIG='{
  "statsd": {
    "useMetrics": '${METRICS_ENABLED:-false}',
    "host": "'${METRICS_HOST:-localhost}'",
    "port": '${METRICS_PORT:-8125}',
    "prefix": "'${METRICS_PREFIX:-ds.}'"
  },
  "runtimeConfig": {
    "filePath": "/var/www/'${COMPANY_NAME}'/config/runtime.json"
  },
  "security": {
    "allowLocalNetworkAccessIframes": '${ALLOW_LOCAL_NETWORK_ACCESS_IFRAMES:-false}'
  },
  "services": {
    "CoAuthoring": {
      '${EDITOR_STORAGE_CONFIG}'
      "sql": {
        "type": "'${DB_TYPE:-postgres}'",
        "dbHost": "'${DB_HOST:-localhost}'",
        "dbPort": '${DB_PORT:-5432}',
        "dbUser": "'${DB_USER:=onlyoffice}'",
        "dbName": "'${DB_NAME:-${DB_USER}}'",
        "dbPass": "'${DB_PWD:-onlyoffice}'"
      },
      "redis": '${REDIS_SECTION}',
      "token": {
        "enable": {
          "browser": '${JWT_ENABLED:=true}',
          "request": {
            "inbox": '${JWT_ENABLED_INBOX:-${JWT_ENABLED}}',
            "outbox": '${JWT_ENABLED_OUTBOX:-${JWT_ENABLED}}'
          }
        },
        "inbox": {
          "header": "'${JWT_HEADER_INBOX:-${JWT_HEADER:=Authorization}}'",
          "inBody": '${JWT_IN_BODY:=false}'
        },
        "outbox": {
          "header": "'${JWT_HEADER_OUTBOX:-${JWT_HEADER}}'",
          "inBody": '${JWT_IN_BODY}'
        }
      },
      "secret": {
        "inbox": {
          "string": "'${JWT_SECRET_INBOX:-${JWT_SECRET}}'"
        },
        "outbox": {
          "string": "'${JWT_SECRET_OUTBOX:-${JWT_SECRET}}'"
        },
        "browser": {
          "string": "'${JWT_SECRET}'"
        },
        "session": {
          "string": "'${JWT_SECRET}'"
        }
      },
      "request-filtering-agent" : {
        "allowPrivateIPAddress": '${ALLOW_PRIVATE_IP_ADDRESS:-false}',
        "allowMetaIPAddress": '${ALLOW_META_IP_ADDRESS:-false}',
        "allowIPAddressList": '${ALLOW_IP_ADDRESS_LIST:-[]}',
        "denyIPAddressList": '${DENY_IP_ADDRESS_LIST:-[]}'
      }
    }
  },
  "queue": {
    "type": "'${AMQP_TYPE:=rabbitmq}'"
  },
  "activemq": {
    "connectOptions": {
      "port": "'${AMQP_PORT:=5672}'",
      "host": "'${AMQP_HOST:=localhost}'",
      "username": "'${AMQP_USER:=guest}'",
      "password": "'${AMQP_PWD:=guest}'",
      "transport": "'${ACTIVEMQ_TRANSPORT}'"
    }
  },
  "rabbitmq": {
    "url": "'${AMQP_URI:-${AMQP_PROTO:-amqp}://${AMQP_USER}:${AMQP_PWD}@${AMQP_HOST}:${AMQP_PORT}${AMQP_VHOST:-/}}'"
  },
  "wopi": {
    "enable": '${WOPI_ENABLED:-false}',
    "privateKey": "'${WOPI_PRIVATE_KEY}'",
    "privateKeyOld": "'${WOPI_PRIVATE_KEY_OLD}'",
    "publicKey": "'${WOPI_PUBLIC_KEY}'",
    "publicKeyOld": "'${WOPI_PUBLIC_KEY_OLD}'",
    "modulus": "'${WOPI_MODULUS_KEY}'",
    "modulusOld": "'${WOPI_MODULUS_KEY_OLD}'",
    "exponent": '${WOPI_EXPONENT_KEY:=65537}',
    "exponentOld": '${WOPI_EXPONENT_KEY_OLD:-${WOPI_EXPONENT_KEY}}'
  },
  "FileConverter": {
    "converter": {
        "maxprocesscount": 0.001,
        "maxDownloadBytes": '${FILECONVERTER_MAX_DOWNLOAD_BYTES:-524288000}',
        "inputLimits": [
          { "type": "docx;dotx;docm;dotm", "zip": { "uncompressed": "'${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-500MB}'", "template": "*.xml" } },
          { "type": "xlsx;xltx;xlsm;xltm", "zip": { "uncompressed": "'${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-500MB}'", "template": "*.xml" } },
          { "type": "pptx;ppsx;potx;pptm;ppsm;potm", "zip": { "uncompressed": "'${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-500MB}'", "template": "*.xml" } },
          { "type": "vsdx;vstx;vssx;vsdm;vstm;vssm", "zip": { "uncompressed": "'${FILECONVERTER_INPUT_LIMIT_UNCOMPRESSED:-500MB}'", "template": "*.xml" } }
        ],
        "signingKeyStorePath": "/var/www/'${COMPANY_NAME}'/config/signing-keystore.p12"
    }
  },
  "storage": {
    "fs": {
      "folderPath": "/var/lib/'${COMPANY_NAME}'/documentserver/App_Data/cache/files/'${STORAGE_SUBDIRECTORY_NAME:-latest}'",
      "secretString": "'${SECURE_LINK_SECRET:-verysecretstring}'"
    },
    "storageFolderName": "files/'${STORAGE_SUBDIRECTORY_NAME:-latest}'"
  },
  "persistentStorage": {
    "fs": {
      "folderPath": "/var/lib/'${COMPANY_NAME}'/documentserver/App_Data/cache/files",
      "secretString": "'${SECURE_LINK_SECRET:-verysecretstring}'"
    },
    "storageFolderName": "files"
  }
}'

# Validate each input separately without exposing configuration in jq diagnostics.
if ! jq -es 'length == 1 and (.[0] | type) == "object"' <<<"$NODE_CONFIG" >/dev/null 2>&1; then
  echo "Generated configuration must be a valid JSON object; check environment-derived settings." >&2
  exit 1
fi
if ! jq -es 'length == 1 and (.[0] | type) == "object"' <<<"$NODE_CONFIG_OVERRIDE" >/dev/null 2>&1; then
  echo "Supplied NODE_CONFIG must be a valid JSON object." >&2
  exit 1
fi

# Explicit NODE_CONFIG values override generated defaults. The documents go to
# jq on stdin: on its command line they would be readable by every process on
# the node. See redis_merge_node_config for the Redis-specific steps.
NODE_CONFIG=$(printf '%s\n%s\n' "$NODE_CONFIG" "$NODE_CONFIG_OVERRIDE" |
  redis_merge_node_config "$REDIS_LOCAL_CONFIG")
unset NODE_CONFIG_OVERRIDE REDIS_SECTION

# Allow configuration generation to be tested without starting services. The
# configuration contains secrets, so it goes to a private file, never to the
# container log.
if [[ "${ENTRYPOINT_CONFIG_ONLY:-false}" == "true" ]]; then
  if [[ -n "${ENTRYPOINT_CONFIG_ONLY_OUTPUT:-}" ]]; then
    (umask 077; set -C; printf '%s\n' "$NODE_CONFIG" > "$ENTRYPOINT_CONFIG_ONLY_OUTPUT")
  else
    echo 'ENTRYPOINT_CONFIG_ONLY: configuration generated but not saved;' \
      'set ENTRYPOINT_CONFIG_ONLY_OUTPUT to a new file path to keep it.' >&2
  fi
  exit 0
fi

WORK_DIR="/var/www/$COMPANY_NAME/documentserver"
BUILD_FONTS=false
BUILD_PLUGINS=false
BUILD_DICTIONARIES=false

OPTIND=1
while getopts ":fpd" opt; do
  case "$opt" in
    f) BUILD_FONTS=true ;;
    p) BUILD_PLUGINS=true ;;
    d) BUILD_DICTIONARIES=true ;;
    \?)
      echo "Unknown option: -$OPTARG" >&2
      exit 2
      ;;
  esac
done

shift $((OPTIND - 1))

if [[ "${BUILD_FONTS}" == "true" ]]; then
  if [[ "$MODE" == "converter" ]]; then
    if [ "$(find "$WORK_DIR/fonts" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      echo -e "\e[0;32m Fonts have already been added, preparatory steps, please wait... \e[0m"
      if [[ -n "$DOCS_SHARDS" ]]; then
        until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8888/index.html || true)" = "200" ]
        do
          sleep 5
        done
      fi
      cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/AllFonts.js $WORK_DIR/sdkjs/common/
      cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/bin/* $WORK_DIR/server/FileConverter/bin/
      echo -e "\e[0;32m Completed \e[0m"
    else
      if [[ -n "$DOCS_SHARDS" ]]; then
        echo -e "\e[0;32m Waiting for Fonts to be added, please wait... \e[0m"
        until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8888/index.html || true)" = "200" ]
        do
          sleep 5
        done
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/AllFonts.js $WORK_DIR/sdkjs/common/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/bin/* $WORK_DIR/server/FileConverter/bin/
      else
        echo -e "\e[0;32m Run Fonts adding, please wait... \e[0m"
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/Images/* $WORK_DIR/sdkjs/common/Images/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/themes/* $WORK_DIR/sdkjs/slide/themes/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/fonts/* $WORK_DIR/fonts/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/custom-k8s/* $WORK_DIR/core-fonts/custom-k8s/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/AllFonts.js $WORK_DIR/sdkjs/common/
        cp -a /var/lib/$COMPANY_NAME/documentserver/buffer/fonts/bin/* $WORK_DIR/server/FileConverter/bin/
      fi
      echo -e "\e[0;32m Fonts have been added successfully \e[0m"
    fi
  fi
fi

if [[ "${BUILD_PLUGINS}" == "true" ]]; then
  if [[ "$MODE" != "converter" ]]; then
    echo -e "\e[0;32m Waiting for Plugins to be added, please wait... \e[0m"
    until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8888/ 2>/dev/null || true)" != "000" ]
    do
      sleep 5
    done
    if [ "$(find "$WORK_DIR/sdkjs-plugins" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      echo -e "\e[0;32m Plugins have been added successfully \e[0m"
    else
      echo -e "\e[0;31m No plugins added \e[0m"
    fi
  fi
fi

if [[ "${BUILD_DICTIONARIES}" == "true" ]]; then
  if [[ "$MODE" == "converter" ]]; then
    echo -e "\e[0;32m Run Dictionaries adding, please wait... \e[0m"
    ( find $WORK_DIR/sdkjs/cell $WORK_DIR/sdkjs/word $WORK_DIR/sdkjs/slide $WORK_DIR/sdkjs/visio -maxdepth 1 -type f \( -name '*.js' -o -name '*.bin' \)
      echo "$WORK_DIR/sdkjs/common/spell/spell/spell.js" ) | while read -r file; do
        chmod 740 "$file"
        dir=$(basename "$(dirname "$file")")
        base_file=$(basename "$file")
        if [[ "${base_file}" == "spell.js" ]]; then
          target_dir="$WORK_DIR/sdkjs/common/spell/$dir"
        else
          target_dir="$WORK_DIR/sdkjs/$dir"
        fi
        cp -a "/var/lib/$COMPANY_NAME/documentserver/buffer/dictionaries/$dir/$base_file" "$target_dir/"
        chmod 440 "$target_dir/$base_file"
    done
    if [ "$(find "$WORK_DIR/dictionaries" -mindepth 1 -maxdepth 1 -print -quit)" ]; then
      if [[ -n "$DOCS_SHARDS" ]]; then
        until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8888/index.html || true)" = "200" ]
        do
          sleep 5
        done
      fi
      echo -e "\e[0;32m Completed \e[0m"
    else
      if [[ -n "$DOCS_SHARDS" ]]; then
        echo -e "\e[0;32m Waiting for Dictionaries to be added, please wait... \e[0m"
        until [ "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:8888/index.html || true)" = "200" ]
        do
          sleep 5
        done
      else
        cp -ra /var/lib/$COMPANY_NAME/documentserver/buffer/dictionaries/dictionaries/* $WORK_DIR/dictionaries/
      fi
      echo -e "\e[0;32m Dictionaries have been added successfully \e[0m"
    fi
  fi
fi

# --------------------------------------------------------------------
# Exec docs service
# --------------------------------------------------------------------
case "$MODE" in
  docservice)
    exec "/var/www/${COMPANY_NAME}/documentserver/server/DocService/docservice" "$@"
    ;;
  converter)
    exec "/var/www/${COMPANY_NAME}/documentserver/server/FileConverter/converter" "$@"
    ;;
  adminpanel)
    exec "/var/www/${COMPANY_NAME}/documentserver/server/AdminPanel/server/adminpanel" "$@"
    ;;
esac
