# Clapshot for TOS 7 · deb application

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
(package version `0.12.1+4`). App Center installs it as a native deb
application; no DockerEngine is required.

Clapshot is a web-based collaborative video review tool. Teams can upload
videos, organize them into folders, comment at exact timecodes, compare
versions, and watch changes synchronize in real time. The backend transcodes
and creates thumbnails with ffmpeg, stores everything in SQLite plus a local
data directory, and uses htwicket for login and user management.

## Architecture

```text
browser
  │  http://<NAS>:18100
  ▼
nginx (private instance, user clapshot)
  ├─ /htwicket/*  → htwicket 127.0.0.1:52155   (login, users, auth_request)
  ├─ /api/*       → clapshot-server 127.0.0.1:8095
  ├─ /videos/*    → /usr/local/clapshot/data/videos
  └─ /*           → /usr/local/clapshot/webui  (static SPA)

clapshot-server (user clapshot) spawns the basic_folders organizer
  └─ /usr/local/clapshot/organizer/bin/clapshot-organizer-basic-folders
```

All three Clapshot processes run as the `clapshot` system user. nginx is a
private instance with its own config, pid and temp directories, so the TOS
system nginx is not modified.

## Package

```text
clapshot_<arch>.deb
├── DEBIAN/control + maintainer scripts
└── /usr/local/clapshot/
    ├── config.ini, clapshot.lang, images/icons/clapshot.svg
    ├── init.d/clapshot.service
    ├── start.sh
    ├── bin/{clapshot-server,htwicket,run-with-conf.sh}
    ├── organizer/                    (Python 3.10 venv)
    ├── server/scripts/               (transcode/thumbnail scripts)
    ├── etc/{nginx.conf,htwicket.toml}
    └── webui.bz2                     (client SPA, extracted on install)
```

- `application_type`: `deb`
- `system_id` / `package`: `clapshot`
- Web UI: host `18100` → nginx
- Internal ports: server `127.0.0.1:8095`, htwicket `127.0.0.1:52155`
- Data: `/Volume1/@apps/clapshot/data` (SQLite, videos, thumbnails, incoming)
- Run user/group: `clapshot`

## Requirements

- TOS 7.1, x86_64 (`amd64`) or aarch64 (`arm64`)
- `ffmpeg`, `mediainfo`, `python3 (>= 3.10)`, `libsqlite3-0`, `jq`,
  `logrotate`, `psmisc`, `nginx` (declared as deb dependencies)
- Host port `18100` free

## Build

The archived upstream binaries and the Python 3.10 organizer venv are not
stored in git. Fetch them first:

```bash
./prepare-payload.sh x86_64
./build_deb.sh x86_64

./prepare-payload.sh aarch64
./build_deb.sh aarch64
```

`prepare-payload.sh` downloads the upstream Clapshot/htwicket debs and the
matching organizer venv tarball from this repository's Release, then extracts
them into `payload/`. `build_deb.sh` runs `validate_deb.sh` and writes
`dist/clapshot_<arch>.deb`.

## Install and first start

Install through App Center (or `apt-get install ./clapshot_<arch>.deb` when
dependencies are already present). The first start:

1. Creates `/Volume1/@apps/clapshot/data` and its subdirectories.
2. Creates the htwicket `admin` user with a random password.
3. Writes the password to
   `/Volume1/@apps/clapshot/data/htwicket/initial_admin_password` and prints it
   once to the service log.
4. Runs the SQLite migrations and starts nginx, clapshot-server and htwicket.

Open `http://<NAS>:18100`, sign in at `/htwicket/login` as `admin`, and change
the password immediately. Create additional users at `/htwicket/admin`.

The `admin` password is only generated while `.htpasswd` is missing or empty.
Upgrades and reinstalls keep the existing users and password.

## Runtime details

- `clapshot.service` is `Type=simple` and runs `start.sh`, which supervises
  htwicket, nginx and clapshot-server. If the stack exits early, it retries up
  to three times; the unit also uses `Restart=always`.
- `ProtectSystem=full` is used deliberately. `ProtectSystem=strict` blocks an
  SQLite table-rebuild migration that needs a writable temporary location on
  TOS, causing the first start to fail.
- The server binds only `127.0.0.1:8095`; only nginx listens on `18100`.
- htwicket cookies are configured for plain HTTP (`insecure_cookies = true`).
  Put a TLS-terminating reverse proxy in front before exposing the UI online.
- Back up `/Volume1/@apps/clapshot/data` to back up the database, videos and
  htwicket users.

## Validation

- x86_64: validated with the final `0.12.1+4` package: App Center install,
  cold start, migrations, HTTP 200 on `/api/health`, htwicket login,
  authenticated SPA, `/videos` access control, WebSocket `101 Switching
  Protocols` with the organizer welcome, upgrade from `0.12.1+3` to `+4` with
  probe/admin-password retention, and clean=false uninstall/reinstall with the
  same data retention. This version also updates the application icon for
  better visibility on light and dark backgrounds.
- aarch64: build and static validation only; no ARM hardware was available.

## Notes

- The Web UI is plain HTTP. Use a TLS-terminating reverse proxy before exposing
  it to the internet.
- The package ships the unmodified upstream Clapshot server/client, the
  basic_folders organizer rebuilt for Python 3.10, and htwicket 0.1.3.
- htwicket is the minimum login layer, not a full identity provider. For SSO,
  replace it with an authenticating reverse proxy and have it set the
  `X-Remote-User-*` headers.

## License

- Clapshot server and client: **GPL-2.0**. Full text in `LICENSE`; source:
  <https://github.com/elonen/clapshot> (v0.12.1).
- basic_folders organizer: **MIT**. Full text in `LICENSE.organizer`.
- htwicket: **MIT OR Apache-2.0**. Full texts in `LICENSE.htwicket.MIT` and
  `LICENSE.htwicket.Apache-2.0`.

This repository distributes the TOS integration files (deb metadata, unit,
start supervisor, nginx/htwicket templates) and the upstream payload. The
organizer venv was rebuilt for Python 3.10 without changing the organizer
source.
