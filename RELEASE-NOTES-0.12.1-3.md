# Clapshot 0.12.1+3 for TOS 7

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
0.12.1: web-based collaborative video review with frame-accurate comments,
folders, uploads, ffmpeg transcoding and htwicket login.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `clapshot_x86_64.deb` | `f7a66c3309998a99500ced5a6e41fb892b98aaf535ef15074af37a3b2e1d8ae0` |
| aarch64 | `clapshot_aarch64.deb` | `d9b599da77d16feb454bf83e51b4f98ece3d8d8105820f03401dc8e51e6fd6be` |
| x86_64 | `clapshot-organizer-py310-x86_64.tar.gz` | `834cca67ccf689bc3dc8856c690ac1a461735e1b73d8a56c7dd4adc8e4294b6a` |
| aarch64 | `clapshot-organizer-py310-aarch64.tar.gz` | `08532e8105f8dd8d823691a45d8209f64d01fee677f81afe6910208d7571ef9a` |

## Details

- Upstream: Clapshot `v0.12.1` (server and client, GPL-2.0), htwicket `v0.1.3`
  (MIT OR Apache-2.0), basic_folders organizer rebuilt for Python 3.10
  (MIT).
- `application_type`: `deb`; `system_id` / `package`: `clapshot`
- Web UI: host `18100`; server `127.0.0.1:8095`; htwicket `127.0.0.1:52155`
- Run user/group: `clapshot` (non-root)
- Data: `/Volume1/@apps/clapshot/data` (SQLite, videos, thumbnails, incoming,
  htwicket users)
- The unit uses `ProtectSystem=full`. `ProtectSystem=strict` blocked the
  `2024-05-13-093800_add_users_table` SQLite migration on TOS because SQLite
  needs a writable temporary location for the table rebuild.

## Validation

x86_64 on TOS 7.1.0498-beta / App Center 1.1.0012 with the exact asset above:

- Fresh App Center manual install: migrations applied on first start, service
  active, `/api/health` HTTP 200, htwicket login HTTP 303, authenticated SPA
  HTTP 200.
- WebSocket `/api/ws` returned `101 Switching Protocols` and the organizer
  welcome message (`serverVersion 0.12.1`, user `admin`, `isAdmin: true`).
- `/videos` returned 302 to login when unauthenticated and 200 when
  authenticated; `/clapshot_client.conf.json` served the runtime client config.
- All Clapshot processes (nginx, clapshot-server, htwicket) ran as the
  `clapshot` user; only nginx listened on `18100`.
- Upgrade from `0.12.1+2` to `0.12.1+3` kept the data file, probe and
  htwicket admin password.
- Clean=false uninstall kept `/Volume1/@apps/clapshot/data`; reinstall kept the
  probe, SQLite database, htwicket users and admin password, and the service
  returned active with HTTP 200.

aarch64: build and static validation only; no ARM hardware was available.

## First start

The first start creates the htwicket `admin` user with a random password and
writes it to:

```text
/Volume1/@apps/clapshot/data/htwicket/initial_admin_password
```

It is printed once to the service log. Sign in at
`http://<NAS>:18100/htwicket/login`, change the password immediately, and
create other users at `/htwicket/admin`.

## Notes

- The Web UI is plain HTTP. Use a TLS-terminating reverse proxy before exposing
  it to the internet.
- htwicket is a minimal login/user layer, not a full identity provider.
- Back up `/Volume1/@apps/clapshot/data` together with the database.

## License

- Clapshot server/client: GPL-2.0, source <https://github.com/elonen/clapshot>.
  Full text in `LICENSE`.
- basic_folders organizer: MIT, full text in `LICENSE.organizer`.
- htwicket: MIT OR Apache-2.0, full texts in `LICENSE.htwicket.MIT` and
  `LICENSE.htwicket.Apache-2.0`.
