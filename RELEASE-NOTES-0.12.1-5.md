# Clapshot 0.12.1.5 for TOS 7

TOS 7 deb application package for [Clapshot](https://github.com/elonen/clapshot)
0.12.1: web-based collaborative video review with frame-accurate comments,
folders, uploads, ffmpeg transcoding and htwicket login.

This is a maintenance and packaging update for the 0.12.1 series. It replaces
`0.12.1+4`, whose version string contained a `+` that the catalogue ingestion
service rejects.

## Changes

- Version string changed to `0.12.1.5` (numeric dot-separated form).
- MediaInfo 22.03 and its runtime libraries are bundled in the package. The
  system `mediainfo` package is no longer a dependency, so installation works
  on a stock TOS system.
- SQLite write concurrency fixed for the organizer: the organizer now takes a
  write transaction up front (`BEGIN IMMEDIATE`) and no longer runs
  `wal_checkpoint(TRUNCATE)` on every connection. This fixes the
  `database is locked` failure during upload ingest.
- The initial administrator password is written only to
  `data/htwicket/initial_admin_password` with `0600` permissions. It is no
  longer written to the system journal or the service log.
- Application data, logs and runtime directories are private (`0700`); the
  SQLite database and logs are `0600`; the unit sets `UMask=0077`.
- The systemd unit adds sandboxing (`CapabilityBoundingSet`,
  `SystemCallFilter=@system-service`, `RestrictAddressFamilies`, `ProcSubset`,
  `PrivateTmp`, `PrivateDevices`, and related options). `systemd-analyze
  security` reports an exposure level of 1.9.
- nginx listens on loopback and the detected LAN address instead of
  `0.0.0.0`, sends CSP, `X-Content-Type-Options`, `X-Frame-Options` and
  `Referrer-Policy` headers, and writes its own error log.
- The Web UI archive is now correctly named `webui.tar.xz` and is extracted
  with `--no-same-owner`.
- License texts, third-party notices, `md5sums` and `Installed-Size` are
  included. `purge` removes the extracted UI and runtime directories.
- The unit no longer sets `Restart=`; the platform owns the restart policy.

## Known limitations

- The upstream server binary is still built against tokio 1.48.0
  (RUSTSEC-2026-0386). The advisory requires a specific unsafe/AsyncFd usage
  pattern and is considered low risk for this application; a rebuild is
  planned with the next upstream server update.
- nginx 1.18 opens the distribution default error log before reading its
  configuration, so a non-fatal startup alert about `/var/log/nginx/error.log`
  can still appear. The application's own error log is configured and used.
- The Web UI is plain HTTP on the LAN address. Use a TLS-terminating reverse
  proxy before exposing it beyond the LAN.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `clapshot_x86_64.deb` | `3a069b72d781ac7ad4763cc9893f2b6acebca22327bf74fdde5b57580a5c845e` |
| aarch64 | `clapshot_aarch64.deb` | `c59810788d1050ab391856fa8a5ff427485f35268133efb1d4c8700e8f3720bf` |
| x86_64 | `clapshot-organizer-py310-x86_64.tar.gz` | `834cca67ccf689bc3dc8856c690ac1a461735e1b73d8a56c7dd4adc8e4294b6a` |
| aarch64 | `clapshot-organizer-py310-aarch64.tar.gz` | `08532e8105f8dd8d823691a45d8209f64d01fee677f81afe6910208d7571ef9a` |

A `SHA256SUMS` file is published with the release assets.

## Validation

x86_64 with the exact asset above, on a TOS 7 test system:

- The system `mediainfo` and its libraries were removed before installation to
  reproduce a stock TOS system. The package installed and started with its
  bundled MediaInfo runtime.
- Upload and ingest of a test video completed; the media record, user folder
  and folder item were created, and two concurrent uploads also completed with
  no `database is locked` errors.
- `/api/health` returned HTTP 200 on loopback and on the LAN address.
- Response headers include CSP, `X-Content-Type-Options`, `X-Frame-Options`
  and `Referrer-Policy`.
- Data, logs and runtime directories are `0700`; the database and logs are
  `0600`.
- Stop/start through the application manager: service inactive and health
  unreachable after stop; active and HTTP 200 after start.
- Clean=false uninstall/reinstall: the probe file, htwicket password hash,
  media records and folder items were retained; the service returned to
  active with HTTP 200 after reinstall.

aarch64: build and static validation only; no ARM hardware was available.

## License

Upstream Clapshot is licensed under **GPL-2.0**. Source:
<https://github.com/elonen/clapshot>. htwicket is MIT OR Apache-2.0.
The basic_folders organizer is MIT. The bundled MediaInfo runtime is
BSD-2-Clause / Zlib / LGPL-2+ as documented in `THIRD-PARTY-NOTICES.md`.
Full license texts are included in the package under `licenses/`.
