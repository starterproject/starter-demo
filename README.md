# STARTER demo (Docker)

Ready-to-run demo plant for [STARTER](https://www.starter-project.org):
core + debugger + STCS SpaceTrack + beep, rules, MySQL history, and Grafana
(ISS map).

Namespace **`STDEMO:`** (avoids colliding with a house `ST:` plant on the same
LAN). Map target: **Colosseum, Rome**.

## License

This packaging tree (scripts, Compose, plant configs, Grafana provisioning,
and `beep.c`) is free software: you can redistribute it and/or modify it
under the terms of the **GNU General Public License** as published by the
Free Software Foundation, either **version 3** of the License, or (at your
option) any later version. See [`COPYING`](COPYING).

STARTER components built into the image (`starter-core`,
`starter-debugger`, `starter-configurable-service`, …) keep their own
licenses from their source packages (GPL-3+ / LGPL-3+ as applicable).

## Requirements

- Linux host with Docker and Compose
- Avahi (`avahi-daemon`) for mDNS peer discovery
- Outbound HTTPS to `api.wheretheiss.at` and `www.starter-project.org`
  (image build downloads Autotools release archives)

## Quick start

From this directory (after unpacking the release tarball):

```bash
./start.sh
```

That script:

1. Creates random local passwords (`.env`, gitignored) if missing  
2. Builds `starter-demo:local` (fetches core + debugger + STCS releases during build)  
3. Starts MySQL + STARTER + Grafana via Compose  

| Service | URL / port |
|---------|------------|
| Grafana | http://127.0.0.1:3000 |
| MySQL   | 127.0.0.1:3307 |
| Debug   | 127.0.0.1:17373 (core debug server; host network) |

Grafana: anonymous **Viewer** (no login). Admin user `admin` with the
password printed by `./start.sh` / `./prepare-env.sh`.

Debugger is already in the image:

```bash
docker exec -it starter-demo starter-debugger --core=127.0.0.1:17373
```

Stop: `docker compose down`

## Secrets only

```bash
./prepare-env.sh          # create or reprint passwords
./prepare-env.sh --force  # rotate (then wipe data/mysql — see --help)
```

## Notes

- On every start, the `starter` entrypoint **ensures** MySQL users (`STWriter` /
  `STReader`) and the STARTER schema exist (initdb alone is not enough if the
  data volume was already created empty).
- `./start.sh` pre-creates `data/grafana` owned by uid **1000** (Grafana’s
  container user); otherwise a root-owned bind mount makes Grafana crash-loop.
- `starter` uses **host network** so Avahi/mDNS peer discovery works.
- First SpaceTrack poll is on the clock minute; Geomap fills after history rows appear.
- Do not commit `.env` or generated `01-users.sql`.
- Authors: see [`AUTHORS`](AUTHORS).
