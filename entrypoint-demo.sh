#!/usr/bin/env bash
# Demo entrypoint: D-Bus + Avahi, ensure MySQL schema/users, then CMD.
set -euo pipefail

DB_HOST="${STARTER_DB_HOST:-127.0.0.1}"
DB_PORT="${STARTER_DB_PORT:-3307}"
DB_NAME="${STARTER_DB_NAME:-STARTER}"
ROOT_PASS="${STARTER_MYSQL_ROOT_PASSWORD:-}"
WRITER_PASS="${STARTER_DB_PASS:-}"
READER_PASS="${MYSQL_STREADER_PASSWORD:-${GRAFANA_STREADER_PASSWORD:-}}"
SKELETON="${STARTER_SQL_SKELETON:-/usr/local/share/starter/sql/skeleton.sql}"

mysql_root() {
  mysql -h"${DB_HOST}" -P"${DB_PORT}" -uroot -p"${ROOT_PASS}" --protocol=tcp "$@"
}

echo "==> starter-demo entrypoint (db=${DB_HOST}:${DB_PORT})"

mkdir -p /var/run/dbus /run/avahi-daemon
rm -f /var/run/dbus/pid /var/run/dbus/system_bus_socket /run/avahi-daemon/pid

dbus-daemon --system --fork
sleep 0.5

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

if [[ -z "${ROOT_PASS}" || -z "${WRITER_PASS}" || -z "${READER_PASS}" ]]; then
  echo "error: need STARTER_MYSQL_ROOT_PASSWORD, STARTER_DB_PASS, MYSQL_STREADER_PASSWORD" >&2
  exit 1
fi

echo "==> waiting for MySQL at ${DB_HOST}:${DB_PORT}"
for i in $(seq 1 90); do
  if mysqladmin ping -h"${DB_HOST}" -P"${DB_PORT}" -uroot -p"${ROOT_PASS}" \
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

echo "==> ensuring STARTER users + schema"
# Passwords are [A-Za-z0-9] from prepare-env.sh — safe unquoted in SQL.
# Keep root in sync with compose/.env (volume reuse can otherwise drift).
# Create plant users for both '%' (Docker nets) and 'localhost'.
mysql_root -e "
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_0900_ai_ci;
ALTER USER 'root'@'%' IDENTIFIED BY '${ROOT_PASS}';
ALTER USER 'root'@'localhost' IDENTIFIED BY '${ROOT_PASS}';
CREATE USER IF NOT EXISTS 'STWriter'@'%' IDENTIFIED BY '${WRITER_PASS}';
CREATE USER IF NOT EXISTS 'STWriter'@'localhost' IDENTIFIED BY '${WRITER_PASS}';
CREATE USER IF NOT EXISTS 'STReader'@'%' IDENTIFIED BY '${READER_PASS}';
CREATE USER IF NOT EXISTS 'STReader'@'localhost' IDENTIFIED BY '${READER_PASS}';
ALTER USER 'STWriter'@'%' IDENTIFIED BY '${WRITER_PASS}';
ALTER USER 'STWriter'@'localhost' IDENTIFIED BY '${WRITER_PASS}';
ALTER USER 'STReader'@'%' IDENTIFIED BY '${READER_PASS}';
ALTER USER 'STReader'@'localhost' IDENTIFIED BY '${READER_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO 'STWriter'@'%';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO 'STWriter'@'localhost';
GRANT SELECT ON \`${DB_NAME}\`.* TO 'STReader'@'%';
GRANT SELECT ON \`${DB_NAME}\`.* TO 'STReader'@'localhost';
FLUSH PRIVILEGES;
"

[[ -f "${SKELETON}" ]] || {
  echo "error: missing skeleton SQL: ${SKELETON}" >&2
  exit 1
}
mysql_root < "${SKELETON}"

# Confirm writer can open the schema before starting the plant.
mysql -h"${DB_HOST}" -P"${DB_PORT}" -uSTWriter -p"${WRITER_PASS}" --protocol=tcp \
  -e "USE \`${DB_NAME}\`; SELECT COUNT(*) AS ok FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='history';" \
  >/dev/null
echo "    STARTER schema ready"

exec "$@"
