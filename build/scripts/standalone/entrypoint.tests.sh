#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors

# Run from the repository root:
#   bash build/scripts/standalone/entrypoint.tests.sh
#   bash build/scripts/standalone/entrypoint.tests.sh --services [existing-image]
#
# The default suite runs without root and requires Bash, jq, GNU timeout, and
# standard GNU utilities. No initialized submodules are needed. It checks
# generated config, DATA_DIR secret
# isolation, and Redis topology connection decisions using a recording nc stub.
#
# --services also requires Docker and checks the bundled Redis startup decision
# beyond ENTRYPOINT_CONFIG_ONLY, using the current scripts in a disposable
# container. Services, the shutdown drain request (curl) and the final process
# handoff are intercepted; this does not test live Redis connectivity or
# saving documents.
# The shutdown test sends SIGTERM to the entrypoint and checks that the drain
# runs before supervisord and the bundled services are stopped, both when the
# drain request succeeds and when it fails, that PG_START_TIMEOUT is applied
# to pg_ctl.conf, and that a bundled RabbitMQ is shut down cleanly. The default
# image is the locally available ghcr.io/euro-office/documentserver:latest-dev;
# no image is pulled or built.
# Only scripts and the config fixture are mounted, read-only, with no network.
# Invoke the supporting harness and --container-services only through --services.
#
# Each entrypoint run has a timeout. Generated config and secrets use temporary
# test directories; failures print captured output and calls before cleanup.
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ENTRYPOINT="$SCRIPT_DIR/entrypoint.sh"
DEFAULT_CONFIG="$SCRIPT_DIR/fixtures/local.json"
TMP_DIR=$(mktemp -d)
CONTAINER_NAME=""
cleanup() {
  local status=$?
  if (( status != 0 )); then
    echo "Standalone entrypoint tests failed (exit $status). Captured diagnostics:" >&2
    local diagnostic_dir="$TMP_DIR"
    if [[ -f "$TMP_DIR/current-case" ]]; then
      local case_name
      case_name=$(cat "$TMP_DIR/current-case")
      echo "Case: $case_name" >&2
      diagnostic_dir="$TMP_DIR/$case_name"
    fi
    while IFS= read -r file; do
      echo "--- ${file#"$TMP_DIR/"} ---" >&2
      cat "$file" >&2
    done < <(find "$diagnostic_dir" -type f \( -name output -o -name calls \) | sort)
  fi
  if [[ -n "$CONTAINER_NAME" ]]; then
    timeout -k 2s 10s docker rm -f "$CONTAINER_NAME" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

SERVICE_START=false
CONFIG_ONLY=true
case "${1:-}" in
  --services)
    image=${2:-ghcr.io/euro-office/documentserver:latest-dev}
    CONTAINER_NAME="eo-entrypoint-tests-$(id -u)-$$"
    printf '%s\n' container_services >"$TMP_DIR/current-case"
    mkdir -p "$TMP_DIR/container_services"
    # Only the scripts and input fixture are mounted, both read-only. All writes
    # and service interception happen in the disposable container's filesystem.
    timeout -k 5s 120s docker run --rm --pull never --network none \
      --name "$CONTAINER_NAME" --user 0 --entrypoint bash \
      --mount "type=bind,src=$SCRIPT_DIR/..,dst=/tests/build/scripts,readonly" \
      "$image" /tests/build/scripts/standalone/entrypoint.service-start-harness.sh \
      >"$TMP_DIR/container_services/output" 2>&1
    cat "$TMP_DIR/container_services/output"
    exit 0
    ;;
  --container-services)
    [[ -f /.dockerenv ]] || { echo 'Service-start tests require a disposable Docker container.' >&2; exit 1; }
    SERVICE_START=true
    CONFIG_ONLY=false
    ;;
  "") ;;
  *) echo "Usage: $0 [--services [existing-image]]" >&2; exit 1 ;;
esac

mkdir -p "$TMP_DIR/bin"
cat >"$TMP_DIR/bin/nc" <<'EOF'
#!/bin/sh
printf 'nc %s\n' "$*" >>"$ENTRYPOINT_CALLS"
exit 0
EOF
chmod +x "$TMP_DIR/bin/nc"

assert_secrets() {
  local case_dir=$1
  [[ $(wc -c <"$case_dir/data/.private/jwt_secret") -eq 32 ]] || return 1
  [[ $(wc -c <"$case_dir/data/.private/secure_link_secret") -eq 20 ]] || return 1
  [[ $(stat -c %a "$case_dir/data/.private") == 700 ]] || return 1
  [[ $(stat -c %a "$case_dir/data/.private/jwt_secret") == 600 ]] || return 1
  [[ $(stat -c %a "$case_dir/data/.private/secure_link_secret") == 600 ]] || return 1
  jq -e --rawfile secret "$case_dir/data/.private/jwt_secret" \
    '.services.CoAuthoring.secret.session.string == $secret' "$case_dir/conf/local.json" >/dev/null || return $?
  [[ ! -e "$case_dir/conf/local.json.tmp" ]]
}

run_entrypoint() {
  local name=$1
  shift
  printf '%s\n' "$name" >"$TMP_DIR/current-case"
  local case_dir="$TMP_DIR/$name"
  mkdir -p "$case_dir/conf" "$case_dir/data"
  cp "${ENTRYPOINT_TEST_CONFIG:-$DEFAULT_CONFIG}" "$case_dir/conf/local.json"
  : >"$case_dir/calls"

  local status=0
  timeout -k 2s 10s env -i \
    PATH="$TMP_DIR/bin:$PATH" \
    ENTRYPOINT_CALLS="$case_dir/calls" \
    EO_ROOT="$case_dir/root" \
    EO_LOG="$case_dir/log" \
    EO_LIB="$case_dir/lib" \
    EO_CONF="$case_dir/conf" \
    DATA_DIR="$case_dir/data" \
    ENTRYPOINT_CONFIG_ONLY="$CONFIG_ONLY" \
    ENTRYPOINT_CONFIG_ONLY_OUTPUT="$case_dir/node-config.json" \
    JWT_ENABLED=false \
    GENERATE_FONTS=false \
    PLUGINS_ENABLED=false \
    AMQP_URI=amqp://unused \
    "$@" \
    sh "$ENTRYPOINT" >"$case_dir/output" 2>&1 || status=$?
  if (( status != 0 )); then
    echo "$name: entrypoint exited $status" >&2
    return "$status"
  fi

  assert_secrets "$case_dir" || { echo "$name: secret isolation assertion failed" >&2; return 1; }
  assert_config "$case_dir/conf/local.json" \
    '.services.CoAuthoring.server.port == 8123 and .FileConverter.converter.maxprocesscount == 2' || return $?

  if [[ $CONFIG_ONLY == true ]]; then
    jq -s '.[0] * .[1]' "$case_dir/conf/local.json" "$case_dir/node-config.json" \
      >"$case_dir/conf/effective.json"
  else
    cp "$case_dir/conf/local.json" "$case_dir/conf/effective.json"
  fi
  printf '%s' "$case_dir/conf/effective.json"
}

assert_config() {
  local config=$1
  local expression=$2
  if ! jq -e "$expression" "$config" >/dev/null; then
    echo "${config#"$TMP_DIR/"}: failed assertion: $expression" >&2
    cat "$config" >&2
    return 1
  fi
}

assert_call_count() {
  local calls=$1 expected=$2 call=$3
  local actual
  actual=$(grep -Fxc -- "$call" "$calls" || true)
  if [[ $actual != "$expected" ]]; then
    echo "$calls: expected $expected calls to '$call', got $actual" >&2
    return 1
  fi
}

# Each case checks observable connection attempts, and in the container also
# checks service startup and successful handoff past the Redis startup guard.
check_topology() {
  local name=$1 topology=$2
  shift 2
  local host config calls wait_count redis_count
  for host in remote localhost; do
    local host_env=()
    [[ $host == remote ]] && host_env=(REDIS_SERVER_HOST=remote-redis)
    config=$(run_entrypoint "${name}_$host" "${host_env[@]}" "$@")
    calls="${config%/conf/effective.json}/calls"
    wait_count=0
    redis_count=0
    if [[ $topology == standalone ]]; then
      [[ $host == remote ]] && wait_count=1
      [[ $host == localhost ]] && redis_count=1
    fi
    assert_call_count "$calls" "$wait_count" 'nc -z -w 3 remote-redis 6379'
    [[ $(grep -c '^nc ' "$calls" || true) == "$wait_count" ]] || {
      echo "$calls: unexpected connection check" >&2
      return 1
    }
    if [[ $SERVICE_START == true ]]; then
      assert_call_count "$calls" "$redis_count" 'service redis-server start'
      assert_call_count "$calls" 1 'service nginx start'
      assert_call_count "$calls" 1 'handoff -- /usr/bin/supervisord'
    fi
  done
}

node_config_sentinel='{"services":{"CoAuthoring":{"redis":{"optionsSentinel":{"name":"mymaster","sentinelRootNodes":[{"host":"sentinel-a","port":26379}]}}}}}'
node_config_cluster='{"services":{"CoAuthoring":{"redis":{"optionsCluster":{"rootNodes":[{"url":"redis://cluster-a:7000"}]}}}}}'

sentinel_options='{
  "name": "saved-master",
  "sentinelRootNodes": [{"host": "saved-sentinel", "port": 26380}],
  "nodeClientOptions": {
    "username": "saved-user", "password": "saved-password", "database": 4,
    "socket": {"tls": true, "ca": "node-ca", "cert": "node-cert", "key": "node-key"}
  },
  "sentinelClientOptions": {
    "username": "saved-sentinel-user", "password": "saved-sentinel-password",
    "socket": {"tls": true, "ca": "sentinel-ca", "cert": "sentinel-cert", "key": "sentinel-key"}
  }
}'
cluster_options='{
  "rootNodes": [{"url": "rediss://saved-cluster:7000"}],
  "defaults": {
    "username": "saved-user", "password": "saved-password",
    "socket": {"tls": true, "ca": "cluster-ca", "cert": "cluster-cert", "key": "cluster-key"}
  },
  "maxCommandRedirections": 20
}'
sentinel_fixture="$TMP_DIR/sentinel.json"
cluster_fixture="$TMP_DIR/cluster.json"
sentinel_base_database_fixture="$TMP_DIR/sentinel-base-database.json"
jq --argjson options "$sentinel_options" '.services.CoAuthoring.redis.optionsSentinel = $options' \
  "$DEFAULT_CONFIG" >"$sentinel_fixture"
jq --argjson options "$cluster_options" '.services.CoAuthoring.redis.optionsCluster = $options' \
  "$DEFAULT_CONFIG" >"$cluster_fixture"
jq '.services.CoAuthoring.redis.options.database = 4' \
  "$DEFAULT_CONFIG" >"$sentinel_base_database_fixture"

for kind in sentinel cluster; do
  fixture_var="${kind}_fixture"
  options_var="${kind}_options"
  config=$(ENTRYPOINT_TEST_CONFIG="${!fixture_var}" run_entrypoint "preserve_$kind")
  assert_config "$config" ".services.CoAuthoring.redis.options${kind^} == ${!options_var}"
  ENTRYPOINT_TEST_CONFIG="${!fixture_var}" check_topology "local_config_$kind" "$kind"
done

check_topology no_topology standalone
check_topology empty_sentinel standalone \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsSentinel":{}}}}}'
check_topology empty_cluster standalone \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsCluster":{}}}}}'
check_topology cluster_defaults standalone \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsCluster":{"defaults":{"socket":{"tls":true}}}}}}}'
check_topology cluster_empty_roots standalone \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsCluster":{"rootNodes":[]}}}}}'
check_topology cluster_invalid_roots standalone \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsCluster":{"rootNodes":"invalid"}}}}}'
check_topology node_config_sentinel sentinel NODE_CONFIG="$node_config_sentinel"
check_topology node_config_cluster cluster NODE_CONFIG="$node_config_cluster"
check_topology env_sentinel sentinel REDIS_SENTINEL_GROUP_NAME=mymaster REDIS_SENTINEL_NODES=sentinel-a:26379
check_topology env_cluster cluster REDIS_CLUSTER_NODES=cluster-a:7000

# Auto-assembly is written only when requested; leaving it unset keeps the
# server default untouched.
config=$(run_entrypoint auto_assembly)
assert_config "$config" '(.services.CoAuthoring | has("autoAssembly")) | not'
config=$(run_entrypoint auto_assembly_on AUTO_ASSEMBLY_ENABLED=yes AUTO_ASSEMBLY_INTERVAL=10m)
assert_config "$config" '
  .services.CoAuthoring.autoAssembly.enable == true and
  .services.CoAuthoring.autoAssembly.interval == "10m"
'
config=$(run_entrypoint auto_assembly_off AUTO_ASSEMBLY_ENABLED=false)
assert_config "$config" '.services.CoAuthoring.autoAssembly.enable == false'

if [[ $SERVICE_START == true ]]; then
  echo 'standalone entrypoint Redis service startup: PASS (24 cases)'

  # Plugin store calls at start: none by default, the update only with
  # PLUGINS_UPDATE_ON_START, PLUGINS_INSTALL passed through, update first.
  cat >"$TMP_DIR/bin/documentserver-pluginsmanager.sh" <<'EOF'
#!/bin/sh
# One write per call: the hand-off logs to the same file at the same time
printf 'pluginsmanager%s\n' "$(printf ' [%s]' "$@")" >>"$ENTRYPOINT_CALLS"
EOF
  chmod +x "$TMP_DIR/bin/documentserver-pluginsmanager.sh"
  check_plugins() {
    local name=$1 expected=$2
    shift 2
    mkdir -p "$TMP_DIR/$name/root/sdkjs-plugins"
    echo '["html"]' >"$TMP_DIR/$name/root/sdkjs-plugins/plugin-list-default.json"
    run_entrypoint "$name" PLUGINS_ENABLED=true "$@" >/dev/null
    local list="$TMP_DIR/$name/root/sdkjs-plugins/plugin-list-default.json"
    expected=${expected//@LIST@/$list}
    # The plugin step runs in the background, after the hand-off
    if [[ -n "$expected" ]]; then
      for _ in $(seq 50); do
        grep -Fq 'Plugins initialization finished' "$TMP_DIR/$name/output" && break
        sleep 0.1
      done
    else
      sleep 1
    fi
    local actual
    actual=$(grep '^pluginsmanager ' "$TMP_DIR/$name/calls" || true)
    [[ "$actual" == "$expected" ]] || {
      printf '%s: expected pluginsmanager calls:\n%s\ngot:\n%s\n' "$name" "$expected" "$actual" >&2
      exit 1
    }
  }
  check_plugins plugins_default ''
  check_plugins plugins_disabled '' PLUGINS_ENABLED=false PLUGINS_UPDATE_ON_START=true PLUGINS_INSTALL=ai
  check_plugins plugins_update 'pluginsmanager [-r] [false] [--update=@LIST@]' PLUGINS_UPDATE_ON_START=yes
  check_plugins plugins_install 'pluginsmanager [-r] [false] [--install=ai, https://example.com/x.plugin]' \
    'PLUGINS_INSTALL=ai, https://example.com/x.plugin'
  check_plugins plugins_both $'pluginsmanager [-r] [false] [--update=@LIST@]\npluginsmanager [-r] [false] [--install=ai]' \
    PLUGINS_UPDATE_ON_START=true PLUGINS_INSTALL=ai
  echo 'standalone entrypoint plugin startup: PASS (5 cases)'

  # A trapped TERM drains open documents before supervisord and the bundled
  # services are stopped. The drain request is checked for both a successful
  # call and a failed one (curl exits non-zero: warning, shutdown continues).
  # PG_START_TIMEOUT must reach the bundled PostgreSQL through pg_ctl.conf,
  # and a bundled RabbitMQ that was started is shut down cleanly.
  # Only the disposable service container can run the entrypoint past
  # configuration generation.
  run_shutdown_drain_case() {
    local name=$1 curl_exit=$2 expect_warning=$3 amqp_uri=${4-amqp://unused}
    local shutdown_dir="$TMP_DIR/$name" entrypoint_pid status drain_call
    drain_call='curl -fsS -X PUT -o /dev/null http://localhost:8000/internal/cluster/inactive'
    printf '%s\n' "$name" >"$TMP_DIR/current-case"
    mkdir -p "$shutdown_dir/conf" "$shutdown_dir/data"
    cp "$DEFAULT_CONFIG" "$shutdown_dir/conf/local.json"
    : >"$shutdown_dir/calls"
    # Start every case from the stock pg_ctl.conf so the check below sees the
    # option written by this run, not left over from the previous case.
    pg_ctl_conf=$(ls /etc/postgresql/*/*/pg_ctl.conf 2>/dev/null | head -n1 || true)
    if [[ -z $pg_ctl_conf ]]; then
      echo "$name: no pg_ctl.conf in the test image" >&2
      return 1
    fi
    printf "pg_ctl_options = ''\n" >"$pg_ctl_conf"
    env -i \
      PATH="$TMP_DIR/bin:$PATH" \
      ENTRYPOINT_CALLS="$shutdown_dir/calls" \
      EO_ROOT="$shutdown_dir/root" \
      EO_LOG="$shutdown_dir/log" \
      EO_LIB="$shutdown_dir/lib" \
      EO_CONF="$shutdown_dir/conf" \
      DATA_DIR="$shutdown_dir/data" \
      ENTRYPOINT_CONFIG_ONLY=false \
      JWT_ENABLED=false \
      GENERATE_FONTS=false \
      PLUGINS_ENABLED=false \
      PG_START_TIMEOUT=42 \
      AMQP_URI="$amqp_uri" \
      ENTRYPOINT_SUPERVISORD_SLEEP=1 \
      ENTRYPOINT_PREPARE_SLEEP=0.2 \
      ENTRYPOINT_CURL_EXIT="$curl_exit" \
      sh "$ENTRYPOINT" >"$shutdown_dir/output" 2>&1 &
    entrypoint_pid=$!

    local i
    for i in $(seq 1 100); do
      grep -Fq 'handoff -- /usr/bin/supervisord' "$shutdown_dir/calls" && break
      if ! kill -0 "$entrypoint_pid" 2>/dev/null; then
        echo "$name: entrypoint exited before starting supervisord" >&2
        return 1
      fi
      sleep 0.1
    done
    grep -Fq 'handoff -- /usr/bin/supervisord' "$shutdown_dir/calls" || {
      echo "$name: supervisord was not started" >&2
      return 1
    }
    if ! grep -Fq "pg_ctl_options = '-t 42'" "$pg_ctl_conf"; then
      echo "$name: PG_START_TIMEOUT was not written to $pg_ctl_conf" >&2
      return 1
    fi
    # Let the stub install its TERM trap before the signal arrives.
    sleep 0.2
    kill -TERM "$entrypoint_pid"
    status=0
    wait "$entrypoint_pid" || status=$?
    if (( status != 0 )); then
      echo "$name: entrypoint exited $status" >&2
      return 1
    fi

    local prepare_line term_line postgres_line rabbit_line
    prepare_line=$(grep -nFx "$drain_call" "$shutdown_dir/calls" | head -n1 | cut -d: -f1 || true)
    term_line=$(grep -nFx 'supervisord TERM' "$shutdown_dir/calls" | head -n1 | cut -d: -f1 || true)
    postgres_line=$(grep -nFx 'service postgresql stop' "$shutdown_dir/calls" | head -n1 | cut -d: -f1 || true)
    rabbit_line=$(grep -nFx 'runuser -u rabbitmq -- rabbitmqctl shutdown' "$shutdown_dir/calls" | head -n1 | cut -d: -f1 || true)
    if [[ -z $prepare_line || -z $term_line || $prepare_line -ge $term_line ]]; then
      echo "$name: documents were not drained before supervisord stopped" >&2
      cat "$shutdown_dir/calls" >&2
      return 1
    fi
    if [[ -z $postgres_line || $term_line -ge $postgres_line ]]; then
      echo "$name: PostgreSQL was stopped before supervisord" >&2
      cat "$shutdown_dir/calls" >&2
      return 1
    fi
    if [[ -n $amqp_uri ]]; then
      if [[ -n $rabbit_line ]]; then
        echo "$name: bundled RabbitMQ was stopped although it was not used" >&2
        cat "$shutdown_dir/calls" >&2
        return 1
      fi
    else
      if [[ -z $rabbit_line || $term_line -ge $rabbit_line ]]; then
        echo "$name: RabbitMQ was not shut down after supervisord stopped" >&2
        cat "$shutdown_dir/calls" >&2
        return 1
      fi
      assert_call_count "$shutdown_dir/calls" 1 'runuser -u rabbitmq -- rabbitmqctl shutdown'
    fi
    if [[ $expect_warning == true ]]; then
      grep -Fq 'WARNING: document server drain failed; stopping anyway.' "$shutdown_dir/output" || {
        echo "$name: missing drain failure warning" >&2
        cat "$shutdown_dir/output" >&2
        return 1
      }
    elif grep -Fq 'WARNING: document server drain failed; stopping anyway.' "$shutdown_dir/output"; then
      echo "$name: unexpected drain failure warning" >&2
      cat "$shutdown_dir/output" >&2
      return 1
    fi
    assert_call_count "$shutdown_dir/calls" 1 "$drain_call"
    assert_call_count "$shutdown_dir/calls" 1 'supervisord TERM'
    assert_call_count "$shutdown_dir/calls" 1 'service postgresql stop'
    assert_call_count "$shutdown_dir/calls" 1 'service redis-server stop'
    assert_call_count "$shutdown_dir/calls" 1 'service nginx stop'
    echo "standalone entrypoint $name: PASS"
  }
  run_shutdown_drain_case shutdown_drain 0 false
  run_shutdown_drain_case shutdown_drain_failure 7 true
  run_shutdown_drain_case shutdown_drain_rabbitmq 0 false ''
  echo 'standalone entrypoint shutdown drain: PASS (3 cases)'
  exit 0
fi

sentinel_nodes_config=$(ENTRYPOINT_TEST_CONFIG="$sentinel_fixture" run_entrypoint sentinel_nodes_override \
  REDIS_SENTINEL_NODES=new-sentinel:26379)
assert_config "$sentinel_nodes_config" "
  .services.CoAuthoring.redis.optionsSentinel == ($sentinel_options |
    .sentinelRootNodes = [{host: \"new-sentinel\", port: 26379}])
"

# Sentinel should inherit the configured base database when the environment
# does not provide an explicit REDIS_SERVER_DB override.
sentinel_base_database_config=$(ENTRYPOINT_TEST_CONFIG="$sentinel_base_database_fixture" \
  run_entrypoint sentinel_base_database REDIS_SENTINEL_NODES=sentinel-a:26379)
assert_config "$sentinel_base_database_config" \
  '(.services.CoAuthoring.redis.optionsSentinel.nodeClientOptions.database // .services.CoAuthoring.redis.options.database) == 4'

sentinel_overrides_config=$(ENTRYPOINT_TEST_CONFIG="$sentinel_fixture" run_entrypoint sentinel_overrides \
  REDIS_SENTINEL_NODES=new-sentinel:26379 REDIS_SENTINEL_GROUP_NAME=new-master \
  REDIS_SERVER_USER=new-user REDIS_SERVER_PASS=new-password REDIS_SERVER_DB=0 \
  REDIS_SENTINEL_USER=new-sentinel-user REDIS_SENTINEL_PASS=new-sentinel-password \
  REDIS_SERVER_TLS=true REDIS_SENTINEL_TLS=true)
assert_config "$sentinel_overrides_config" "
  .services.CoAuthoring.redis.optionsSentinel == ($sentinel_options |
    .name = \"new-master\" |
    .sentinelRootNodes = [{host: \"new-sentinel\", port: 26379}] |
    .nodeClientOptions.username = \"new-user\" |
    .nodeClientOptions.password = \"new-password\" |
    .nodeClientOptions.database = 0 |
    .sentinelClientOptions.username = \"new-sentinel-user\" |
    .sentinelClientOptions.password = \"new-sentinel-password\")
"

cluster_nodes_config=$(ENTRYPOINT_TEST_CONFIG="$cluster_fixture" run_entrypoint cluster_nodes_override \
  REDIS_CLUSTER_NODES='new-cluster:7001,new-cluster-b:7002')
assert_config "$cluster_nodes_config" "
  .services.CoAuthoring.redis.optionsCluster == ($cluster_options |
    .rootNodes = [{url: \"rediss://new-cluster:7001\"}, {url: \"rediss://new-cluster-b:7002\"}])
"

# Enabling TLS must add the flag without dropping the existing socket options.
cluster_ca_fixture="$TMP_DIR/cluster-ca.json"
jq 'del(.services.CoAuthoring.redis.optionsCluster.defaults.socket.tls)' \
  "$cluster_fixture" >"$cluster_ca_fixture"
cluster_overrides_config=$(ENTRYPOINT_TEST_CONFIG="$cluster_ca_fixture" run_entrypoint cluster_overrides \
  REDIS_CLUSTER_NODES=new-cluster:7001 REDIS_SERVER_TLS=true \
  REDIS_SERVER_USER=new-user REDIS_SERVER_PASS=new-password)
assert_config "$cluster_overrides_config" "
  .services.CoAuthoring.redis.optionsCluster == ($cluster_options |
    .rootNodes = [{url: \"rediss://new-cluster:7001\"}] |
    .defaults.username = \"new-user\" | .defaults.password = \"new-password\")
"

for kind in sentinel cluster; do
  previous_config_var="${kind}_overrides_config"
  previous_config="${!previous_config_var}"
  saved_config="${previous_config%/effective.json}/local.json"
  restarted_config=$(ENTRYPOINT_TEST_CONFIG="$saved_config" run_entrypoint "restart_$kind")
  saved_options=$(jq ".services.CoAuthoring.redis.options${kind^}" "$saved_config")
  assert_config "$restarted_config" ".services.CoAuthoring.redis.options${kind^} == $saved_options"
done

# A mounted local.json must not retain settings that came from the environment.
first_sentinel=$(run_entrypoint first_sentinel REDIS_SENTINEL_NODES=sentinel-a:26379 \
  REDIS_SERVER_PASS=temporary-password)
assert_config "$first_sentinel" '.services.CoAuthoring.redis.optionsSentinel.name == "mymaster"'
saved_sentinel="${first_sentinel%/effective.json}/local.json"
assert_config "$saved_sentinel" '
  .services.CoAuthoring.redis.optionsSentinel == {} and
  .services.CoAuthoring.redis.optionsCluster == {} and
  (.services.CoAuthoring.redis.options.password == null)
'
removed_sentinel=$(ENTRYPOINT_TEST_CONFIG="$saved_sentinel" run_entrypoint removed_sentinel \
  REDIS_SERVER_HOST=remote-redis)
assert_config "$removed_sentinel" '
  .services.CoAuthoring.redis.optionsSentinel == {} and
  .services.CoAuthoring.redis.optionsCluster == {}
'
assert_call_count "${removed_sentinel%/conf/effective.json}/calls" 1 'nc -z -w 3 remote-redis 6379'

switched_cluster=$(ENTRYPOINT_TEST_CONFIG="$saved_sentinel" run_entrypoint switched_cluster \
  REDIS_CLUSTER_NODES=cluster-a:7000)
assert_config "$switched_cluster" '
  .services.CoAuthoring.redis.optionsSentinel == null and
  .services.CoAuthoring.redis.optionsCluster.rootNodes == [{url: "redis://cluster-a:7000"}]
'

first_tls=$(run_entrypoint first_tls REDIS_CLUSTER_NODES=cluster-a:7000 REDIS_SERVER_TLS=true)
saved_tls="${first_tls%/effective.json}/local.json"
assert_config "$saved_tls" '(.services.CoAuthoring.redis.options.socket.tls // false) == false'
disabled_tls=$(ENTRYPOINT_TEST_CONFIG="$saved_tls" run_entrypoint disabled_tls \
  REDIS_CLUSTER_NODES=cluster-a:7000 REDIS_SERVER_TLS=false)
assert_config "$disabled_tls" '
  (.services.CoAuthoring.redis.options.socket.tls // false) == false and
  (.services.CoAuthoring.redis.optionsCluster.defaults.socket.tls // false) == false and
  .services.CoAuthoring.redis.optionsCluster.rootNodes == [{url: "redis://cluster-a:7000"}]
'

# A topology deliberately stored in local.json remains available after an
# environment override is removed.
operator_cluster=$(ENTRYPOINT_TEST_CONFIG="$sentinel_fixture" run_entrypoint operator_cluster \
  REDIS_CLUSTER_NODES=cluster-a:7000)
assert_config "$operator_cluster" '
  .services.CoAuthoring.redis.optionsSentinel == null and
  .services.CoAuthoring.redis.optionsCluster.rootNodes == [{url: "redis://cluster-a:7000"}]
'
assert_config "${operator_cluster%/effective.json}/local.json" \
  '.services.CoAuthoring.redis.optionsSentinel.sentinelRootNodes[0].host == "saved-sentinel"'
restored_operator=$(ENTRYPOINT_TEST_CONFIG="${operator_cluster%/effective.json}/local.json" \
  run_entrypoint restored_operator)
assert_config "$restored_operator" \
  ".services.CoAuthoring.redis.optionsSentinel == $sentinel_options and
   .services.CoAuthoring.redis.optionsCluster == {}"

standalone_config=$(run_entrypoint standalone REDIS_SERVER_USER=redis-user REDIS_SERVER_PASS=redis-pass REDIS_SERVER_DB=2)
assert_config "$standalone_config" '
  .services.CoAuthoring.redis.options == {
    username: "redis-user",
    password: "redis-pass",
    database: 2
  } and
  .services.CoAuthoring.redis.optionsCluster == {} and
  .services.CoAuthoring.redis.optionsSentinel == {}
'

cluster_config=$(run_entrypoint cluster \
  REDIS_SERVER_USER=redis-user \
  REDIS_SERVER_PASS=redis-pass \
  REDIS_CLUSTER_NODES="cluster-a:7000 redis://cluster-b:7001")
assert_config "$cluster_config" '
  .services.CoAuthoring.redis.optionsCluster == {
    rootNodes: [
      {url: "redis://cluster-a:7000"},
      {url: "redis://cluster-b:7001"}
    ],
    defaults: {username: "redis-user", password: "redis-pass"}
  } and
  .services.CoAuthoring.redis.optionsSentinel == null
'

sentinel_config=$(run_entrypoint sentinel \
  REDIS_SERVER_USER=redis-user \
  REDIS_SERVER_PASS=redis-pass \
  REDIS_SERVER_DB=2 \
  REDIS_SENTINEL_GROUP_NAME=mymaster \
  REDIS_SENTINEL_NODES="sentinel-a:26379, sentinel-b:26380" \
  REDIS_SENTINEL_USER=sentinel-user \
  REDIS_SENTINEL_PASS=sentinel-pass)
assert_config "$sentinel_config" '
  .services.CoAuthoring.redis.optionsCluster == null and
  .services.CoAuthoring.redis.optionsSentinel == {
    name: "mymaster",
    sentinelRootNodes: [
      {host: "sentinel-a", port: 26379},
      {host: "sentinel-b", port: 26380}
    ],
    nodeClientOptions: {
      database: 2,
      username: "redis-user",
      password: "redis-pass"
    },
    sentinelClientOptions: {
      username: "sentinel-user",
      password: "sentinel-pass"
    }
  }
'

for tls in false true; do
  standalone_tls_config=$(run_entrypoint "standalone_tls_$tls" REDIS_SERVER_TLS="$tls")
  assert_config "$standalone_tls_config" "
    (.services.CoAuthoring.redis.options.socket.tls // false) == $tls
  "
  cluster_tls_config=$(run_entrypoint "cluster_tls_$tls" \
    REDIS_SERVER_TLS="$tls" REDIS_CLUSTER_NODES='cluster-a:7000')
  scheme=redis
  [[ "$tls" == true ]] && scheme=rediss
  assert_config "$cluster_tls_config" "
    (.services.CoAuthoring.redis.optionsCluster.defaults.socket.tls // false) == $tls and
    .services.CoAuthoring.redis.optionsCluster.rootNodes == [{url: \"$scheme://cluster-a:7000\"}]
  "
  for sentinel_tls in false true; do
    sentinel_tls_config=$(run_entrypoint "sentinel_tls_${tls}_$sentinel_tls" \
      REDIS_SERVER_TLS="$tls" REDIS_SENTINEL_TLS="$sentinel_tls" REDIS_SENTINEL_NODES='sentinel-a:26379')
    assert_config "$sentinel_tls_config" "
      (.services.CoAuthoring.redis.options.socket.tls // false) == $tls and
      (.services.CoAuthoring.redis.optionsSentinel.nodeClientOptions | has(\"socket\") | not) and
      (.services.CoAuthoring.redis.optionsSentinel.sentinelClientOptions.socket.tls // false) == $sentinel_tls
    "
  done
done

empty_tls_config=$(run_entrypoint empty_tls REDIS_SERVER_TLS= REDIS_SENTINEL_TLS=)
assert_config "$empty_tls_config" '.services.CoAuthoring.redis.options | has("socket") | not'

expect_failure() {
  local name=$1
  local expected=$2
  shift 2
  printf '%s\n' "$name" >"$TMP_DIR/current-case"
  local case_dir="$TMP_DIR/$name"
  mkdir -p "$case_dir/conf" "$case_dir/data"
  cp "${ENTRYPOINT_TEST_CONFIG:-$DEFAULT_CONFIG}" "$case_dir/conf/local.json"

  local status=0
  timeout -k 2s 10s env -i \
    PATH="$TMP_DIR/bin:$PATH" \
    ENTRYPOINT_CALLS="$case_dir/calls" \
    EO_ROOT="$case_dir/root" \
    EO_LOG="$case_dir/log" \
    EO_LIB="$case_dir/lib" \
    EO_CONF="$case_dir/conf" \
    DATA_DIR="$case_dir/data" \
    ENTRYPOINT_CONFIG_ONLY=true \
    JWT_ENABLED=false \
    AMQP_URI=amqp://unused \
    "$@" \
    sh "$ENTRYPOINT" >"$case_dir/output" 2>&1 || status=$?
  if (( status == 0 || status == 124 || status == 137 )); then
    echo "$name: expected a validation failure, got exit $status" >&2
    return 1
  fi
  if ! grep -Fq "$expected" "$case_dir/output"; then
    echo "$name: missing diagnostic: $expected" >&2
    return 1
  fi
}

expect_failure invalid_redis_tls "REDIS_SERVER_TLS='invalid' is not a recognized boolean" REDIS_SERVER_TLS=invalid
expect_failure invalid_sentinel_tls "REDIS_SENTINEL_TLS='invalid' is not a recognized boolean" REDIS_SENTINEL_TLS=invalid
expect_failure invalid_database 'the Redis database must be a non-negative integer' REDIS_SERVER_DB=oops
expect_failure invalid_sentinel_database 'the Redis database must be a non-negative integer' \
  REDIS_SERVER_DB=oops REDIS_SENTINEL_NODES='sentinel-a:26379'
expect_failure conflicting_node_config 'Redis Sentinel and Redis Cluster cannot be configured together' \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"optionsSentinel":{"name":"mymaster"},
    "optionsCluster":{"rootNodes":[{"url":"redis://cluster-a:7000"}]}}}}}'

redis_test_config() { run_entrypoint "$@"; }
# Writes the fixture with LOCAL_JSON merged in and prints its path.
redis_test_local_fixture() {
  local local_json=$1 name=$2
  jq --argjson settings "$local_json" '. * $settings' "$DEFAULT_CONFIG" >"$TMP_DIR/$name.local.json"
  printf '%s' "$TMP_DIR/$name.local.json"
}
redis_test_local_config() {
  local fixture
  fixture=$(redis_test_local_fixture "$1" "$2")
  shift
  ENTRYPOINT_TEST_CONFIG="$fixture" run_entrypoint "$@"
}
redis_test_local_failure() {
  local fixture
  fixture=$(redis_test_local_fixture "$1" "$2")
  shift
  ENTRYPOINT_TEST_CONFIG="$fixture" expect_failure "$@"
}
REDIS_TEST_PASSWORD_VAR=REDIS_SERVER_PASS
REDIS_TEST_LOCAL_SENTINEL_FALLBACK=false
. "$SCRIPT_DIR/../redis-topology.test-cases.sh"

# Credentials in local.json survive REDIS_SERVER_USER=default without
# REDIS_SERVER_PASS, for the base options and for Sentinel node clients. The
# configured username applies, not `default`.
local_password_fixture="$TMP_DIR/local-password.json"
jq '.services.CoAuthoring.redis.options += {username: "app", password: "file-pass"}' \
  "$DEFAULT_CONFIG" >"$local_password_fixture"
for topology in standalone sentinel; do
  topology_env=()
  [[ $topology == sentinel ]] && topology_env=(REDIS_SENTINEL_NODES=sentinel-a:26379)
  config=$(ENTRYPOINT_TEST_CONFIG="$local_password_fixture" run_entrypoint "local_password_$topology" \
    REDIS_SERVER_USER=default "${topology_env[@]}")
  assert_config "$config" '
    .services.CoAuthoring.redis.options == {username: "app", password: "file-pass"} and
    (.services.CoAuthoring.redis.options + (.services.CoAuthoring.redis.optionsSentinel // {} |
      .nodeClientOptions // {})) == {username: "app", password: "file-pass"}
  '
done

# A `default` username left in local.json by an older entrypoint stays
# unauthenticated instead of becoming a username without a password.
stale_username_fixture="$TMP_DIR/stale-username.json"
jq '.services.CoAuthoring.redis.options.username = "default"' "$DEFAULT_CONFIG" >"$stale_username_fixture"
config=$(ENTRYPOINT_TEST_CONFIG="$stale_username_fixture" run_entrypoint stale_username REDIS_SERVER_USER=default)
assert_config "$config" '.services.CoAuthoring.redis.options == {username: "default", password: ""}'

# The TLS flags also apply to a topology configured in local.json.
plain_sentinel_fixture="$TMP_DIR/plain-sentinel.json"
jq 'del(.services.CoAuthoring.redis.optionsSentinel.nodeClientOptions.socket.tls,
  .services.CoAuthoring.redis.optionsSentinel.sentinelClientOptions.socket.tls)' \
  "$sentinel_fixture" >"$plain_sentinel_fixture"
config=$(ENTRYPOINT_TEST_CONFIG="$plain_sentinel_fixture" run_entrypoint local_sentinel_env_tls \
  REDIS_SERVER_TLS=true REDIS_SENTINEL_TLS=true)
assert_config "$config" "
  .services.CoAuthoring.redis.optionsSentinel == $sentinel_options
"
plain_cluster_fixture="$TMP_DIR/plain-cluster.json"
jq '.services.CoAuthoring.redis.optionsCluster.rootNodes = [{url: "redis://saved-cluster:7000"}] |
  del(.services.CoAuthoring.redis.optionsCluster.defaults.socket.tls)' \
  "$cluster_fixture" >"$plain_cluster_fixture"
config=$(ENTRYPOINT_TEST_CONFIG="$plain_cluster_fixture" run_entrypoint local_cluster_env_tls REDIS_SERVER_TLS=true)
assert_config "$config" "
  .services.CoAuthoring.redis.optionsCluster == $cluster_options
"

# One leftover Sentinel variable without a Sentinel address keeps the bundled
# Redis instead of pointing discovery at it.
for stray in REDIS_SENTINEL_PASS=stray REDIS_SENTINEL_USERNAME=stray REDIS_SENTINEL_GROUP_NAME=stray; do
  case_name="stray_${stray%%=*}"
  config=$(run_entrypoint "$case_name" "$stray")
  assert_config "$config" '((.services.CoAuthoring.redis.optionsSentinel // {}) | length) == 0'
  grep -Fq 'ignoring REDIS_SENTINEL_* settings' "$TMP_DIR/$case_name/output" || {
    echo "$case_name: missing warning" >&2
    exit 1
  }
done

# A leftover Sentinel variable next to REDIS_CLUSTER_NODES is ignored too.
config=$(run_entrypoint stray_with_cluster REDIS_SENTINEL_GROUP_NAME=stray REDIS_SENTINEL_PASS=stray \
  REDIS_CLUSTER_NODES=cluster-a:7000)
assert_config "$config" '
  .services.CoAuthoring.redis.optionsCluster.rootNodes == [{url: "redis://cluster-a:7000"}] and
  .services.CoAuthoring.redis.optionsSentinel == null
'
grep -Fq 'ignoring REDIS_SENTINEL_* settings' "$TMP_DIR/stray_with_cluster/output" || {
  echo 'stray_with_cluster: missing warning' >&2
  exit 1
}

# Sentinel variables without REDIS_SENTINEL_NODES apply to a Sentinel
# configured in local.json or NODE_CONFIG, which keeps its addresses.
for source in local override; do
  case_name="config_sentinel_env_settings_$source"
  sentinel_settings=(REDIS_SENTINEL_GROUP_NAME=env-master
    REDIS_SENTINEL_USER=env-sentinel-user REDIS_SENTINEL_PASS=env-sentinel-pass REDIS_SENTINEL_TLS=true)
  # NODE_CONFIG overrides the environment, local.json does not.
  if [[ $source == local ]]; then
    expected_name=env-master
    config=$(ENTRYPOINT_TEST_CONFIG="$sentinel_fixture" run_entrypoint "$case_name" "${sentinel_settings[@]}")
  else
    expected_name=mymaster
    config=$(run_entrypoint "$case_name" "${sentinel_settings[@]}" NODE_CONFIG="$node_config_sentinel")
  fi
  assert_config "$config" '
    .services.CoAuthoring.redis.optionsSentinel.name == "'"$expected_name"'" and
    (.services.CoAuthoring.redis.optionsSentinel.sentinelRootNodes | length) == 1 and
    .services.CoAuthoring.redis.optionsSentinel.sentinelRootNodes[0].host != "localhost" and
    (.services.CoAuthoring.redis.optionsSentinel.sentinelClientOptions |
      .username == "env-sentinel-user" and .password == "env-sentinel-pass" and .socket.tls == true)
  '
  if grep -Fq 'ignoring REDIS_SENTINEL_* settings' "$TMP_DIR/$case_name/output"; then
    echo "$case_name: Sentinel settings were ignored" >&2
    exit 1
  fi
done

# Configuration-only mode without an output file says so.
config_only_dir="$TMP_DIR/config_only_no_output"
mkdir -p "$config_only_dir/conf" "$config_only_dir/data"
cp "$DEFAULT_CONFIG" "$config_only_dir/conf/local.json"
timeout -k 2s 10s env -i PATH="$TMP_DIR/bin:$PATH" ENTRYPOINT_CALLS="$config_only_dir/calls" \
  EO_ROOT="$config_only_dir/root" EO_LOG="$config_only_dir/log" EO_LIB="$config_only_dir/lib" \
  EO_CONF="$config_only_dir/conf" DATA_DIR="$config_only_dir/data" ENTRYPOINT_CONFIG_ONLY=true \
  JWT_ENABLED=false GENERATE_FONTS=false PLUGINS_ENABLED=false AMQP_URI=amqp://unused \
  sh "$ENTRYPOINT" >"$config_only_dir/output" 2>&1
grep -Fq 'set ENTRYPOINT_CONFIG_ONLY_OUTPUT' "$config_only_dir/output" || {
  echo 'config_only_no_output: missing note' >&2
  exit 1
}

# Redis secrets stay off jq command lines and out of the entrypoint output, and
# the configuration file is private.
real_jq=$(command -v jq)
mkdir -p "$TMP_DIR/argv-bin"
cat >"$TMP_DIR/argv-bin/jq" <<EOF
#!/bin/sh
printf '%s\n' "\$*" >>"\$JQ_ARGV_LOG"
exec "$real_jq" "\$@"
EOF
chmod +x "$TMP_DIR/argv-bin/jq"
: >"$TMP_DIR/argv.log"
config=$(run_entrypoint argv PATH="$TMP_DIR/argv-bin:$TMP_DIR/bin:$PATH" JQ_ARGV_LOG="$TMP_DIR/argv.log" \
  REDIS_SERVER_USER=app REDIS_SERVER_PASS=redis-pass-on-argv \
  REDIS_SENTINEL_NODES=sentinel-a:26379 REDIS_SENTINEL_USER=sentinel-user-on-argv REDIS_SENTINEL_PASS=sentinel-pass-on-argv \
  NODE_CONFIG='{"services":{"CoAuthoring":{"redis":{"options":{"socket":{"key":"override-key-on-argv"}}}}}}')
[[ -s "$TMP_DIR/argv.log" ]] || { echo 'argv: jq wrapper was not used' >&2; exit 1; }
for secret in redis-pass-on-argv sentinel-user-on-argv sentinel-pass-on-argv override-key-on-argv; do
  if grep -Fq -- "$secret" "$TMP_DIR/argv.log"; then
    echo "argv: $secret appeared on a jq command line" >&2
    exit 1
  fi
  if grep -Fq -- "$secret" "$TMP_DIR/argv/output"; then
    echo "argv: $secret appeared in the entrypoint output" >&2
    exit 1
  fi
  grep -Fq -- "$secret" "$config" || { echo "argv: $secret missing from the configuration" >&2; exit 1; }
done
[[ $(stat -c %a "$TMP_DIR/argv/node-config.json") == 600 ]] || {
  echo 'argv: configuration file is not private' >&2
  exit 1
}

echo 'standalone entrypoint Redis configuration: PASS'
