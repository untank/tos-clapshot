# Clapshot 0.12.1.6 for TOS 7

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
0.12.1: web-based collaborative video review with frame-accurate comments,
folders, uploads, ffmpeg transcoding and htwicket login.

## Changes

- The front-end bundle is now shipped under the fixed filename
  `/usr/local/clapshot/webui.bz2` as required for TOS WebUI applications. The
  archive is a bzip2-compressed tar containing `index.html` and the SPA assets,
  and is extracted to `/usr/local/clapshot/webui` during installation. The
  previous `webui.tar.xz` name is no longer used.
- Added `PRIVACY.md` covering data storage, retention, user rights, security
  measures, third-party services and the deletion channel. `config.ini.help`
  now points to it.
- Added license notices and attribution details for Clapshot (GPL-2.0),
  htwicket (MIT OR Apache-2.0), the basic_folders organizer (MIT) and the
  bundled MediaInfo runtime (BSD-2-Clause / Zlib / LGPL-2+).
- Upstream Clapshot 0.12.1 binaries and functionality are unchanged.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `clapshot_x86_64.deb` | `950860b21a6b48c4a374f041196a657bdcfc46388b25ad8757fa8a86c56360ae` |
| aarch64 | `clapshot_aarch64.deb` | `3596f304be273b5ed9dc6271f67a446c80dd19583cc7ac1ae7f61574d172bcb6` |
| x86_64 | `clapshot-organizer-py310-x86_64.tar.gz` | `834cca67ccf689bc3dc8856c690ac1a461735e1b73d8a56c7dd4adc8e4294b6a` |
| aarch64 | `clapshot-organizer-py310-aarch64.tar.gz` | `08532e8105f8dd8d823691a45d8209f64d01fee677f81afe6910208d7571ef9a` |

A `SHA256SUMS` file is published with the release assets.

## Details

- Upstream: Clapshot `v0.12.1` (server and client, GPL-2.0), htwicket `v0.1.3`
  (MIT OR Apache-2.0), basic_folders organizer rebuilt for Python 3.10 (MIT).
- `application_type`: `deb`; `system_id` / `package`: `clapshot`
- Web UI: host `18100`; server `127.0.0.1:8095`; htwicket `127.0.0.1:52155`
- Run user/group: `clapshot` (non-root)
- Data: `/Volume1/@apps/clapshot/data` (SQLite, videos, thumbnails, incoming,
  htwicket users)
- The unit uses `ProtectSystem=full`. `ProtectSystem=strict` blocked the
  `2024-05-13-093800_add_users_table` SQLite migration on TOS because SQLite
  needs a writable temporary location for the table rebuild.

## Validation

x86_64 on TOS 7.1 with the exact asset above, installed through App Center:

- Upgrade from `0.12.1.5` to `0.12.1.6`: package version refreshed, service
  active, `/api/health` returned HTTP 200, `/htwicket/login` returned HTTP 200,
  the authenticated SPA and its JavaScript asset loaded with HTTP 200, and
  `/usr/local/clapshot/webui.bz2` was installed and extracted to `webui/`.
  The existing database, htwicket password hash, probe files and data
  directory were retained.
- App Center stop/start: service inactive and `/api/health` unreachable after
  stop; active and HTTP 200 after start.
- Clean=false uninstall/reinstall: the package was removed, `/usr/local/clapshot`
  was cleaned, and the data directory remained; reinstall returned the service
  to active with HTTP 200 and retained the database, htwicket password hash,
  probe files and media data.
- Data, logs and runtime directories are mode `0700`; the database, logs and
  htwicket password files are mode `0600`.

aarch64: build and static validation only; no ARM hardware was available.

## Privacy

See [PRIVACY.md](PRIVACY.md) for data storage, retention, user rights, security
measures, third-party services and the deletion channel.

## First start

The first start creates the htwicket `admin` user with a random password and
writes it to:

```text
/Volume1/@apps/clapshot/data/htwicket/initial_admin_password
```

Sign in at `http://<NAS>:18100/htwicket/login`, change the password
immediately, and create other users at `/htwicket/admin`.

## License

Upstream Clapshot is licensed under **GPL-2.0**. Source:
<https://github.com/elonen/clapshot>. htwicket is MIT OR Apache-2.0.
The basic_folders organizer is MIT. The bundled MediaInfo runtime is
BSD-2-Clause / Zlib / LGPL-2+. Full license texts are included in the package
under `licenses/`.
