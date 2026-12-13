# STARTER demo (Docker)

Ready-to-run demo plant for [STARTER](https://www.starter-project.org):
core + STCS SpaceTrack + beep, rules, MySQL history, and Grafana (ISS map).

Namespace **`STDEMO:`** (avoids colliding with a house `ST:` plant on the same
LAN). Map target: **Colosseum, Rome**.

## License

This packaging tree (scripts, Compose, plant configs, Grafana provisioning,
and `beep.c`) is free software: you can redistribute it and/or modify it
under the terms of the **GNU General Public License** as published by the
Free Software Foundation, either **version 3** of the License, or (at your
option) any later version. See [`COPYING`](COPYING).

STARTER components built into the image (`starter-core`,
`starter-configurable-service`, …) keep their own licenses from their
source packages (GPL-3+ / LGPL-3+ as applicable).

## Secrets (random, local only)

Passwords are **not** baked into the Docker image. On first setup,
`./prepare-env.sh` generates random credentials, writes them to **gitignored**
files (`.env`, `01-users.sql`), and **prints them on the console**.

```bash
cd demo
./prepare-env.sh          # create .env + 01-users.sql, print passwords
# or
./prepare-env.sh --force  # rotate (then wipe data/mysql — see below)
```

Re-running without `--force` keeps the existing `.env` and reprints the
current passwords.

Rotate + re-init MySQL (destroys local demo DB):

```bash
docker compose down
rm -rf data/mysql
./prepare-env.sh --force
docker compose --env-file .env up -d
```

## Build image

From `docker-build/` (needs `dist/starter-core-*.tar.gz` and
`dist/starter-configurable-service-*.tar.gz`):

```bash
docker build -f demo/Dockerfile -t starter-demo:local .
```

## Run

```bash
cd demo
./prepare-env.sh                    # once (or --force after wipe)
docker compose --env-file .env up -d
```

| Service | URL / port |
|---------|------------|
| Grafana | http://127.0.0.1:3000 |
| MySQL   | 127.0.0.1:3307 |

Grafana: anonymous **Viewer** (no login). Admin user `admin` with the
password printed by `prepare-env.sh`.

Stop: `docker compose down`  
Legacy host plant (no image): `./run-plant.sh` (optional; still uses `.env` DB if present).

## Notes

- `starter` uses **host network** so Avahi/mDNS peer discovery works (Linux).
- First SpaceTrack poll is on the clock minute; Geomap fills after history rows appear.
- Do not commit `.env` or generated `01-users.sql`.
- Authors: see [`AUTHORS`](AUTHORS).
