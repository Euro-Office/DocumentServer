#!/usr/bin/env bash
# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors

# provision-deb.sh — Vagrant provisioner for Debian/Ubuntu VMs.
# Installs prerequisites, the .deb package from /pkgs, and starts all services.
# The VM is left running for manual inspection.
set -euo pipefail

PKG_DIR="/pkgs"
DEB=$(ls "${PKG_DIR}"/*.deb 2>/dev/null | head -1 || true)

if [ -z "$DEB" ]; then
  echo "ERROR: No .deb found in ${PKG_DIR}. Run 'make packages' first." >&2
  exit 1
fi

echo "========================================================"
echo " Installing: $(basename "$DEB")"
echo "========================================================"

# ---------------------------------------------------------------------------
# 1. Install prerequisites
# ---------------------------------------------------------------------------
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq

# On Debian (not Ubuntu) the ttf-mscorefonts-installer package lives in the
# 'contrib' component, which is not enabled by default.
if [ "$(. /etc/os-release && echo "$ID")" = "debian" ]; then
  if ! grep -qE "^deb .* contrib" /etc/apt/sources.list 2>/dev/null; then
    # Insert 'contrib' after 'main' on every deb line (works regardless of
    # whether non-free-firmware or other components follow main).
    sed -i '/^deb / { /contrib/! s/\bmain\b/main contrib/ }' /etc/apt/sources.list
    apt-get update -qq
  fi
fi

apt-get install -y --no-install-recommends \
  postgresql redis-server rabbitmq-server \
  nginx supervisor \
  curl sudo ca-certificates apt-utils

# ---------------------------------------------------------------------------
# 2. Start and configure PostgreSQL
# ---------------------------------------------------------------------------
systemctl enable --now postgresql
sleep 2

# The package's debconf defaults use 'ds' for db-user, db-pwd, and db-name
# (M4_ONLYOFFICE_VALUE=ds). Create matching credentials.
sudo -u postgres psql -tc "SELECT 1 FROM pg_roles WHERE rolname='ds'" \
  | grep -q 1 || \
  sudo -u postgres psql -c "CREATE USER ds WITH PASSWORD 'ds';"

sudo -u postgres psql -tc "SELECT 1 FROM pg_database WHERE datname='ds'" \
  | grep -q 1 || \
  sudo -u postgres psql -c "CREATE DATABASE ds OWNER ds;"

# ---------------------------------------------------------------------------
# 3. Start Redis and RabbitMQ
# ---------------------------------------------------------------------------
systemctl enable --now redis-server
systemctl enable --now rabbitmq-server

# ---------------------------------------------------------------------------
# 4. Pre-seed debconf and install the .deb
# ---------------------------------------------------------------------------
echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" \
  | debconf-set-selections

# Pre-answer debconf questions so postinst doesn't prompt and uses the
# PostgreSQL credentials created above.
cat <<EOF | debconf-set-selections
ds ds/db-type select postgres
ds ds/db-host string localhost
ds ds/db-port string 5432
ds ds/db-user string ds
ds ds/db-pwd  password ds
ds ds/db-name string ds
EOF

# Remove previous installation so this acts as a clean reinstall
PKG_NAME=$(dpkg-deb -f "$DEB" Package)
if dpkg -l "$PKG_NAME" 2>/dev/null | grep -q "^ii"; then
  echo "Package ${PKG_NAME} already installed — removing before reinstall."
  apt-get remove --purge -y "$PKG_NAME" || true
fi
apt-get install -y --fix-broken "$DEB"

# ---------------------------------------------------------------------------
# 5. Start document server services
# ---------------------------------------------------------------------------
# Flush cache to generate ds-cache.conf for nginx
if command -v documentserver-flush-cache.sh &>/dev/null; then
  documentserver-flush-cache.sh -r false || true
fi

# Enable and start the document server systemd services
for svc in ds-docservice ds-converter ds-metrics; do
  if systemctl list-unit-files "${svc}.service" &>/dev/null; then
    systemctl enable --now "${svc}" || true
  fi
done

# Restart nginx to pick up the document server config
systemctl restart nginx || true

systemctl start ds-example || true

# ---------------------------------------------------------------------------
# 6. Print status
# ---------------------------------------------------------------------------
echo ""
echo "========================================================"
echo " Provisioning complete"
echo "========================================================"
echo ""
echo "Services:"
for svc in postgresql redis-server rabbitmq-server nginx ds-docservice ds-converter ds-metrics; do
  printf "  %-25s %s\n" "$svc" "$(systemctl is-active "$svc" 2>/dev/null || echo 'unknown')"
done
echo ""
echo "Healthcheck URL (inside VM):  curl -sf http://localhost/healthcheck"
echo "Healthcheck URL (from host):  curl -sf http://localhost:<forwarded-port>/healthcheck"
echo ""
echo "The document server may take a minute to fully initialize (font generation, etc.)."
echo "SSH in with:  vagrant ssh <vm-name>"
