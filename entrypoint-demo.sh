#!/usr/bin/env bash
# Demo entrypoint: system D-Bus + Avahi (in-container), wait for MySQL, then CMD.
set -euo pipefail

DB_HOST="${STARTER_DB_HOST:-127.0.0.1}"
DB_PORT="${STARTER_DB_PORT:-3307}"

echo "==> starter-demo entrypoint (db=${DB_HOST}:${DB_PORT})"

mkdir -p /var/run/dbus /run/avahi-daemon
rm -f /var/run/dbus/pid /var/run/dbus/system_bus_socket /run/avahi-daemon/pid

dbus-daemon --system --fork
# Give the bus a moment before Avahi attaches
sleep 0.5

# Minimal Avahi config for container + host network
if [[ ! -f /etc/avahi/avahi-daemon.conf.stdemo ]]; then
  cat > /etc/avahi/avahi-daemon.conf <<'EOF'
[server]
use-ipv4=yes
use-ipv6=no
disallow-other-stacks=no
enable-dbus=yes

[wide-area]
enable-wide-area=yes

[publish]
publish-hinfo=no
publish-workstation=no

[reflector]
enable-reflector=no
EOF
fi

/usr/sbin/avahi-daemon -D
sleep 0.5

echo "==> waiting for MySQL at ${DB_HOST}:${DB_PORT}"
for i in $(seq 1 90); do
  if mysqladmin ping -h"${DB_HOST}" -P"${DB_PORT}" -uroot -p"${STARTER_MYSQL_ROOT_PASSWORD:-stdemo-root}" \
      --protocol=tcp --silent 2>/dev/null; then
    echo "    MySQL ready (${i}s)"
    break
  fi
  if [[ "${i}" -eq 90 ]]; then
    echo "error: MySQL not ready at ${DB_HOST}:${DB_PORT}" >&2
    exit 1
  fi
  sleep 1
done

exec "$@"
