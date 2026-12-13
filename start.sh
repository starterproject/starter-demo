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

echo "==> Building starter-demo:local (downloads Autotools releases during build)"
docker build -t starter-demo:local .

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

Stop:  docker compose down

EOF
