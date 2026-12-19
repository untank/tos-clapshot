# Clapshot for TOS 7 · deb application

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
(package version `0.12.1.6`). App Center installs it as a native deb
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
    ├── bin/{clapshot-server,htwicket,mediainfo,run-with-conf.sh}
    ├── organizer/                    (Python 3.10 venv)
    ├── mediainfo/                    (bundled MediaInfo runtime and libraries)
    ├── licenses/                     (license texts and third-party notices)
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
- `ffmpeg`, `python3 (>= 3.10)`, `libsqlite3-0`, `jq`, `logrotate`, `psmisc`,
  `nginx` (declared as deb dependencies)
- MediaInfo 22.03 and its runtime libraries are bundled in the package; the
  system `mediainfo` package is not required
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
matching organizer venv tarball from this repository's Release, applies the
organizer concurrency fixes, and fetches the pinned MediaInfo runtime via
`prepare-mediainfo.sh`. `build_deb.sh` runs `validate_deb.sh` and writes
`dist/clapshot_<arch>.deb`.

## Install and first start

Install through App Center (or `apt-get install ./clapshot_<arch>.deb` when
dependencies are already present). The first start:

1. Creates `/Volume1/@apps/clapshot/data` and its subdirectories.
2. Creates the htwicket `admin` user with a random password.
3. Writes the password to
   `/Volume1/@apps/clapshot/data/htwicket/initial_admin_password` with `0600`
   permissions. It is not written to the system journal or service log.
4. Runs the SQLite migrations and starts nginx, clapshot-server and htwicket.

Open `http://<NAS>:18100`, sign in at `/htwicket/login` as `admin`, and change
the password immediately. Create additional users at `/htwicket/admin`.

The `admin` password is only generated while `.htpasswd` is missing or empty.
Upgrades and reinstalls keep the existing users and password.

## Runtime details

- `clapshot.service` is `Type=simple` and runs `start.sh`, which supervises
  htwicket, nginx and clapshot-server. If the stack exits early, it retries up
  to three times. The unit does not set `Restart=`; the TOS application manager
  owns the restart policy.
- `postinst` does not call `systemctl enable`; the TOS application manager owns
  start/stop and boot autostart on TOS 7.1.
- `ProtectSystem=full` is used deliberately. `ProtectSystem=strict` blocks an
  SQLite table-rebuild migration that needs a writable temporary location on
  TOS, causing the first start to fail.
- The server binds only `127.0.0.1:8095`. nginx listens on loopback and on the
  detected LAN address (`18100`), not on `0.0.0.0`.
- The service runs with `UMask=0077`. Application data, logs and runtime
  directories are `0700`; the SQLite database and logs are `0600`.
- htwicket cookies are `HttpOnly` and `SameSite=Lax`. They are configured for
  plain HTTP (`insecure_cookies = true`). Put a TLS-terminating reverse proxy in
  front and set `insecure_cookies = false` before exposing the UI beyond the
  LAN.
- nginx adds CSP, `X-Content-Type-Options`, `X-Frame-Options` and
  `Referrer-Policy` headers.
- Back up `/Volume1/@apps/clapshot/data` to back up the database, videos and
  htwicket users.

## Privacy

See [PRIVACY.md](PRIVACY.md) for data storage, retention, user rights, security
measures, third-party services and the deletion channel.

## Validation

- x86_64: the exact final `0.12.1.6` package is validated on a TOS 7 device
  through App Center before release: install/upgrade, cold start, migrations,
  upload and ingest (no `database is locked`), HTTP 200 on `/api/health`,
  htwicket login, SPA from `webui.bz2`, `/videos` access control, stop/start,
  clean=false uninstall/reinstall with data retention, and purge cleanup. The
  result is recorded in `RELEASE-NOTES-0.12.1-6.md`.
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
- Bundled MediaInfo runtime: MediaInfo/libmediainfo **BSD-2-Clause**,
  ZenLib/tinyxml2 **Zlib**, libmms **LGPL-2+**. See
  `THIRD-PARTY-NOTICES.md` and the `licenses/` directory in the package.

This repository distributes the TOS integration files (deb metadata, unit,
start supervisor, nginx/htwicket templates) and the upstream payload. The
organizer venv was rebuilt for Python 3.10 without changing the organizer
source.
