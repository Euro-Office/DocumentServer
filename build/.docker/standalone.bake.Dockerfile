# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors

# ==============================================================================
# MODULE DOCKERFILE
# This file is not meant to be built standalone. It is consumed by the 
# docker-bake.hcl files in the parent monorepos.
#
# REQUIRED CONTEXTS:
# - packages: final packages of documentserver
# ==============================================================================

#### FINAL UBUNTU ####
FROM ubuntu:24.04 AS finalubuntu
ARG PRODUCT_VERSION
ARG BUILD_NUMBER
ARG BUILD_ROOT=/package

ARG COMPANY_NAME_LOW
ARG PRODUCT_NAME_LOW

ARG EO_ROOT=/var/www/${COMPANY_NAME_LOW}/${PRODUCT_NAME_LOW}
ARG EO_LOG=/var/log/${COMPANY_NAME_LOW}/${PRODUCT_NAME_LOW}
ARG EO_CONF=/etc/${COMPANY_NAME_LOW}/${PRODUCT_NAME_LOW}

# Avoid interactive prompts during package install
ARG DEBIAN_FRONTEND=noninteractive

ENV EO_ROOT=${EO_ROOT}
ENV EO_LOG=${EO_LOG}
ENV EO_CONF=${EO_CONF}
ENV COMPANY_NAME_LOW=${COMPANY_NAME_LOW}
ENV PRODUCT_NAME_LOW=${PRODUCT_NAME_LOW}

# Pin the UIDs/GIDs of every account that ends up owning persisted state.
#
# Debian allocates system UIDs in package-configuration order, which makes them
# a side effect of the package set: adding --no-install-recommends below for
# v9.3.3 dropped dbus's `messagebus` account from this layer and slid postgres
# from 103 to 102, so Postgres volumes written by v9.3.2 suddenly had a datadir
# owned by what is now `rabbitmq` and the server refused to start (#314).
#
# These are the values v9.3.3 shipped, so pinning them changes nothing for
# existing volumes; entrypoint.sh repairs the ones written before that. The
# adduser/useradd calls in the package postinst scripts (and in the .deb's own
# postinst, for `ds`) are no-ops when the account already exists, so the
# packages adopt these accounts as they are.
RUN groupadd -r -g 103 redis    && useradd -r -u 101 -g redis    -d /var/lib/redis      -s /usr/sbin/nologin redis    && \
    groupadd -r -g 104 postgres && useradd -r -u 102 -g postgres -d /var/lib/postgresql -s /bin/bash        postgres && \
    groupadd -r -g 105 rabbitmq && useradd -r -u 103 -g rabbitmq -d /var/lib/rabbitmq   -s /usr/sbin/nologin rabbitmq && \
    groupadd -r -g 107 ds       && useradd -r -u 105 -g ds       -d ${EO_ROOT}          -s /usr/sbin/nologin ds

ARG OS_UPDATE_STAMP
# apt doesn't retry a 404 or a size mismatch, which a mirror server that lags
# behind the index gives for a while: try again on a fresh index
RUN for attempt in 1 2 3 4 5; do \
        apt-get update && \
        apt-get upgrade -yq && \
        ACCEPT_EULA=Y apt-get install -yq --no-install-recommends \
            postgresql postgresql-client redis-server rabbitmq-server \
            nginx sudo nginx-extras supervisor jq util-linux \
            netcat-openbsd xxd openssl tini && \
        # ttf-mscorefonts-installer is installed below without accepting the
        # Microsoft EULA on purpose: the EULA does not allow redistributing the
        # fonts in a published image, and accepting it here would bind every
        # admin who pulls the image to a license they never saw. With
        # ACCEPT_MSCOREFONTS_EULA=true the entrypoint accepts it per container
        # on first start and downloads the fonts then (see entrypoint.sh).
        apt-get install -yq \
            adduser ca-certificates certbot coreutils curl libasound2t64 \
            libcairo2 libcurl4t64 libcurl3t64-gnutls libgtk-3-0t64 libstdc++6 \
            libxml2 libxss1 libxtst6 logrotate ttf-mscorefonts-installer xvfb \
            zlib1g && \
        break; \
        [ "$attempt" -lt 5 ] || exit 1; \
        sleep 60; \
    done && \
    rm -rf /var/lib/apt/lists/*

# Create the 'ds' user that is required by OnlyOffice scripts
#RUN useradd -r -s /bin/false ds || true

# --- install ${COMPANY_NAME_LOW} .deb package
# RabbitMQ is started directly rather than via `service rabbitmq-server start`
# for the same reason as in entrypoint.sh: the init script's
# `start-stop-daemon --background` wedges under a huge RLIMIT_NOFILE, which
# would hang the build on hosts that hand containers one (#326). Its mnesia
# database is dropped again afterwards -- the node name follows the container
# hostname, so `rabbit@buildkitsandbox` is never read at runtime.
#
# The readiness wait is a poll for the same reason as start_rabbitmq() in
# entrypoint.sh: `-detached` returns before the node registers with epmd, and
# until it does `rabbitmqctl await_startup` fails outright instead of waiting
# out its timeout. A single call therefore lost the race on three of four CI
# builders, exiting 69 after seven seconds with "epmd reports: node 'rabbit'
# not running at all". On timeout the wait is repeated unsuppressed so
# rabbitmqctl's own diagnostics reach the build log before the build fails.
#
# Postgres is stopped before the layer is committed. A cluster left running
# here ships as a crashed datadir, and every container without a volume on
# /var/lib/postgresql then starts with crash recovery, whose fsync of the whole
# datadir can outlast the 60 s pg_ctl timeout on slow storage (#180).
#
# The packages are bind-mounted rather than copied in. The packages context
# holds both the .deb and the .rpm (~1.2 GB together), and a COPY commits them
# to a layer of their own that a later `rm` cannot shrink (#76).
#
# The package's Ubuntu dependencies come from the daily-cached layer above, so
# this per-commit layer normally needs no apt mirror. apt-get update only runs
# when that list falls behind document-server-package/deb/template/control.m4.
#
# DS_PLUGIN_INSTALLATION=false skips the postinst plugin download from the
# plugin store: the image ships the bundled plugins. The entrypoint updates
# them at start only with PLUGINS_UPDATE_ON_START=true.
ARG TARGETARCH
RUN --mount=type=bind,from=packages,target=/mnt/packages \
    (pg_createcluster 16 main || true) && \
    service postgresql start && \
    runuser -u rabbitmq -- rabbitmq-server -detached && \
    ( timeout 60 runuser -u rabbitmq -- sh -c \
        'until rabbitmqctl -q await_startup --timeout 5 >/dev/null 2>&1; do sleep 1; done' \
      || runuser -u rabbitmq -- rabbitmqctl await_startup --timeout 5 ) && \
    sudo -u postgres psql -c "CREATE USER eurooffice WITH password 'eurooffice';" && \
    sudo -u postgres psql -c "CREATE DATABASE eurooffice OWNER eurooffice;" && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-type string postgres" | debconf-set-selections && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-host string localhost" | debconf-set-selections && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-port string 5432" | debconf-set-selections && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-user string eurooffice" | debconf-set-selections && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-pwd password eurooffice" | debconf-set-selections && \
    echo "${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW} ds/db-name string eurooffice" | debconf-set-selections && \
    DEB=/mnt/packages/${COMPANY_NAME_LOW}-${PRODUCT_NAME_LOW}_${PRODUCT_VERSION}-${BUILD_NUMBER}_${TARGETARCH}.deb && \
    (DS_DOCKER_INSTALLATION=true DS_PLUGIN_INSTALLATION=false apt-get install -yq "$DEB" || \
     (echo "WARNING: .deb dependencies missing from the cached layer, see control.m4" >&2 && \
      apt-get update && DS_DOCKER_INSTALLATION=true DS_PLUGIN_INSTALLATION=false apt-get install -yq "$DEB")) && \
    (runuser -u rabbitmq -- rabbitmqctl shutdown || true) && \
    service postgresql stop && \
    rm -rf /var/lib/rabbitmq/mnesia /var/lib/apt/lists/* /tmp/*
# The .deb postinst applies server/schema/postgresql/createdb.sql at build time
# (postinst.m4: install_db is not gated on DS_DOCKER_INSTALLATION), which is why the
# explicit psql call that used to live here was redundant. It does not help when the
# Postgres datadir is a fresh volume or DB_HOST points at an external server, so
# entrypoint.sh re-applies it idempotently at boot (ensure_db_schema).

# --- Final setup ---
COPY build/configs/standalone/supervisor/ /etc/supervisor/conf.d/
COPY --chmod=755 build/scripts/standalone/entrypoint.sh /entrypoint.sh
COPY --chmod=755 build/scripts/redis-topology.sh /usr/local/lib/euro-office/redis-topology.sh
COPY build/scripts/lib/bool.sh build/scripts/lib/log-dirs.sh build/scripts/lib/fonts-fingerprint.sh /usr/local/lib/euro-office/

# Give the 'ds' service user a writable HOME. supervisord runs as root and does
# not reset HOME when dropping to user=ds, so without this the node services
# inherit HOME=/root and fail to write their cache (e.g. sharp/pkg extracting
# native modules to ~/.cache), disabling image processing. HOME is set per
# program in the supervisor confs; this just ensures the directory exists.
RUN mkdir -p /home/ds && chown ds:ds /home/ds

#RUN mkdir -p ${EO_ROOT}/documentserver-example/files

#RUN mkdir -p ${EO_ROOT}/server/Common/config && \
#    echo '{}' > ${EO_ROOT}/server/Common/config/runtime.json

#RUN mkdir -p /var/lib/${COMPANY_NAME_LOW} #&& \
#    chown -R ds:ds /var/www/${COMPANY_NAME_LOW} /var/lib/${COMPANY_NAME_LOW} /var/log/${COMPANY_NAME_LOW}

# Generate AllFonts.js, font thumbnails, presentation themes and the x2t JS
# cache at build time (as the cluster image does) instead of on every
# container start, and pin the static cache tag to this build.
#
# Before, entrypoint.sh regenerated all of this on every start, which took
# ~27 s (24 s of it allthemesgen), and documentserver-generate-allfonts.sh then
# rotated the nginx cache tag to md5(date to the minute). Every restart thus
# changed the /<version>-<hash>/ prefix of all static URLs, and every returning
# user re-downloaded the whole editor (~9.5 MB, ~1 s of nginx gzip CPU each).
#
# The tag only depends on the build, so it changes with every published build
# and stays put across restarts and container re-creation. Explicit rotations
# (pluginsmanager, AdminPanel font upload, manual flush-cache) are unchanged.
#
# The fingerprint of the font inputs lets entrypoint.sh regenerate (and rotate
# the tag) only when custom or system fonts actually change.
ARG DS_VERSION_HASH
ARG BUILD_COMMITS
RUN /usr/bin/documentserver-generate-allfonts.sh true && \
    /usr/bin/documentserver-flush-cache.sh -r false \
      -h "$(echo "${PRODUCT_VERSION}-${BUILD_NUMBER}-${DS_VERSION_HASH}-${BUILD_COMMITS}" | md5sum | cut -c1-32)" && \
    . /usr/local/lib/euro-office/fonts-fingerprint.sh && \
    fonts_fingerprint ${EO_ROOT} > ${EO_ROOT}/.fonts-fingerprint

# tini is PID 1: it forwards SIGTERM/SIGINT to entrypoint.sh, which drains open
# documents before stopping supervisord, and reaps orphaned children of the
# bundled daemons and node services.
ENTRYPOINT ["/usr/bin/tini", "--", "/entrypoint.sh"]
