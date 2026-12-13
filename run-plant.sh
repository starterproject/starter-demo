#!/usr/bin/env bash
# Start STDEMO plant on the host (Avahi + installed starter bins).
# Prerequisites: docker compose up -d (MySQL on 127.0.0.1:3307).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN="${ROOT}/run"
LOG="${ROOT}/logs"
PLANT="${ROOT}/plant"
BEEP_BIN="${RUN}/beep-example"

DB_HOST=127.0.0.1
DB_PORT=3307
DB_USER=STWriter
DB_PASS=
DB_NAME=STARTER

if [[ -f "${ROOT}/.env" ]]; then
  # shellcheck disable=SC1091
  set -a
  # shellcheck source=/dev/null
  source "${ROOT}/.env"
  set +a
  DB_PASS="${MYSQL_STWRITER_PASSWORD:-}"
fi
[[ -n "${DB_PASS}" ]] || {
  echo "error: missing MYSQL_STWRITER_PASSWORD — run ./prepare-env.sh first" >&2
  exit 1
}

mkdir -p "${RUN}" "${LOG}"

if [[ ! -x "${BEEP_BIN}" ]]; then
  echo "==> building beep-example → ${BEEP_BIN}"
  gcc -O2 -o "${BEEP_BIN}" "${ROOT}/../../core/examples/beep.c" \
    $(pkg-config --cflags --libs starter-core gobject-2.0) \
    -Wl,-rpath,/usr/local/lib
fi

wait_mysql() {
  local i
  for i in $(seq 1 60); do
    if docker exec starter-demo-mysql mysqladmin ping -h127.0.0.1 -uroot -p"${MYSQL_ROOT_PASSWORD:-}" --silent 2>/dev/null; then
      return 0
    fi
    sleep 1
  done
  echo "error: demo MySQL not ready on :3307" >&2
  return 1
}

stop_pids() {
  local f
  for f in core.pid spacetrack.pid beep.pid; do
    if [[ -f "${RUN}/${f}" ]]; then
      kill "$(cat "${RUN}/${f}")" 2>/dev/null || true
      rm -f "${RUN}/${f}"
    fi
  done
}

if [[ "${1:-}" == "stop" ]]; then
  stop_pids
  echo "plant stopped"
  exit 0
fi

wait_mysql
stop_pids

echo "==> starter-core (STDEMO)"
nohup starter-core \
  -m '^STDEMO:.*' \
  -R "${PLANT}/iss-beep.conf" \
  --db-host="${DB_HOST}" --db-port="${DB_PORT}" \
  --db-user="${DB_USER}" --db-pass="${DB_PASS}" --db-name="${DB_NAME}" \
  >"${LOG}/core.log" 2>&1 &
echo $! >"${RUN}/core.pid"

sleep 2

echo "==> STDEMO:SpaceTrack"
nohup starter-configurable-service --config "${PLANT}/space-track.stcs.xml" \
  >"${LOG}/spacetrack.log" 2>&1 &
echo $! >"${RUN}/spacetrack.pid"

echo "==> STDEMO:Beep"
nohup "${BEEP_BIN}" --history STDEMO:Beep \
  >"${LOG}/beep.log" 2>&1 &
echo $! >"${RUN}/beep.pid"

echo "plant up:"
echo "  core        pid $(cat "${RUN}/core.pid")  log ${LOG}/core.log"
echo "  spacetrack  pid $(cat "${RUN}/spacetrack.pid")  log ${LOG}/spacetrack.log"
echo "  beep        pid $(cat "${RUN}/beep.pid")  log ${LOG}/beep.log"
echo "Grafana: http://127.0.0.1:3000  (dashboard STARTER demo — ISS)"
