#!/usr/bin/env bash
# One-shot: secrets (if needed) → build image (fetches releases) → compose up.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${ROOT}"

if [[ ! -f "${ROOT}/.env" ]]; then
  "${ROOT}/prepare-env.sh"
else
  echo "Using existing .env (passwords: ./prepare-env.sh reprints them)."
fi

# Pre-create bind-mount dirs. Docker creates missing mount points as root;
# Grafana runs as uid 1000 and needs a writable data dir on first start.
mkdir -p "${ROOT}/data/grafana" "${ROOT}/data/mysql"
if [[ "$(stat -c '%u' "${ROOT}/data/grafana" 2>/dev/null || echo 0)" != "1000" ]]; then
  echo "==> Fixing ownership of data/grafana (uid 1000)"
  docker run --rm -v "${ROOT}/data:/data" alpine:3.20 \
    chown -R 1000:1000 /data/grafana
fi

echo "==> Building starter-demo:local (downloads Autotools releases during build)"
docker build -t starter-demo:local .

# Compose prefers variables already in the shell over --env-file; drop ours so
# .env always wins (avoids stale passwords from a previous session).
unset MYSQL_ROOT_PASSWORD MYSQL_STWRITER_PASSWORD MYSQL_STREADER_PASSWORD \
  GRAFANA_ADMIN_PASSWORD GRAFANA_STREADER_PASSWORD

echo "==> Starting compose stack"
docker compose --env-file .env up -d

# shellcheck disable=SC1091
set -a
# shellcheck source=/dev/null
source "${ROOT}/.env"
set +a

cat <<EOF

Demo is up.
  Grafana:  http://127.0.0.1:3000/   (anonymous Viewer; admin / ${GRAFANA_ADMIN_PASSWORD})
  MySQL:    127.0.0.1:3307
  Debugger: docker exec -it starter-demo starter-debugger --core=127.0.0.1:17373

Stop:  docker compose down

EOF
