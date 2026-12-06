# Clapshot 0.12.1+4 for TOS 7

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
0.12.1: web-based collaborative video review with frame-accurate comments,
folders, uploads, ffmpeg transcoding and htwicket login.

This update replaces the application icon. The previous icon was white on a
transparent background, which made it hard to see in light-themed views. The
new icon uses a dark rounded tile, the white Clapshot mark and an amber border
taken from the Clapshot UI accent color.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `clapshot_x86_64.deb` | `f70c003418ebc470a6e5b53b4d871c09ba8650631180a41df0a02ed6c551d81d` |
| aarch64 | `clapshot_aarch64.deb` | `e71341128d271475c35e2212c8fafa7deacdadbc80ced6d65a0a4ecc9b7ef710` |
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

x86_64 with the exact asset above:

- Upgrade from `0.12.1+3` to `0.12.1+4`: package version refreshed, service
  active, `/api/health` HTTP 200, htwicket login HTTP 200, `/videos` HTTP 302
  for unauthenticated clients. The database, probe file and admin password
  hash were retained.
- App Center stop/start: service inactive after stop, active after start,
  `/api/health` HTTP 200.
- clean=false uninstall and reinstall: service active, `/api/health` HTTP 200,
  and the database, probe file and admin password hash were retained.
- The installed icon is the new 512 × 512 dark-tile icon.

aarch64: build and static validation only; no ARM hardware was available.

## License

Upstream Clapshot is licensed under **GPL-2.0**. Source:
<https://github.com/elonen/clapshot>. htwicket is MIT OR Apache-2.0.
The basic_folders organizer is MIT. Full license texts are included in this
repository. This package distributes the upstream application and the
integration files for TOS 7.
