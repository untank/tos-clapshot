# Clapshot Privacy Policy

Effective date: 2026-12-19

This privacy policy describes the TOS 7 application package **Clapshot**
(`clapshot`). It covers the integration files in this repository and the
service configuration they deploy. Clapshot itself is an upstream open-source
project; its own documentation and privacy practices also apply.

## 1. Scope

The application package runs Clapshot server, the htwicket login gateway and a
private nginx instance as the non-root `clapshot` system user. The package
does not operate a remote service, does not create an external account, does
not include analytics or telemetry, and does not send application data to the
publisher or to TerraMaster.

## 2. Data stored by the application

Clapshot stores the following data in the application data directory on the
NAS:

- the SQLite database (`clapshot.sqlite`) with media records, folders,
  comments, playback state and other application metadata;
- uploaded and processed videos, thumbnails and incoming files;
- htwicket users, password hashes, sidecar fields, session state and the
  generated initial administrator password under `data/htwicket`;
- runtime configuration, logs and temporary files under the application
  directories.

The default data location is:

```text
/Volume1/@apps/clapshot/data
```

The data stays on the NAS. The package does not upload it to the publisher or
to TerraMaster.

## 3. Retention

Data is retained until the user deletes it. The application does not apply an
automatic retention period and does not create backups outside the data
directory. Backups are the user's responsibility.

## 4. User rights and deletion channel

The user can:

- view, upload, organize and delete media, folders and comments through the
  Clapshot web interface;
- manage users and change passwords through the htwicket admin interface;
- correct or delete data by editing the data directory;
- delete all application data by removing `/Volume1/@apps/clapshot/data` or by
  uninstalling the application with the data-removal option.

To request information about this policy, open an issue at:

<https://github.com/untank/tos-clapshot/issues>

## 5. Security measures

- The service runs as the dedicated non-root `clapshot` system user.
- The systemd unit applies sandboxing including
  `CapabilityBoundingSet`, `SystemCallFilter=@system-service`,
  `RestrictAddressFamilies`, `ProtectSystem=full`, `ProtectHome`,
  `PrivateTmp`, `PrivateDevices` and related restrictions.
- Application data, logs and runtime directories are mode `0700`; the SQLite
  database and logs are mode `0600`.
- An administrator account is created on first start with a random password
  stored in `data/htwicket/initial_admin_password` with mode `0600`. The
  password is not written to the system journal or service log. Change it
  after the first login.
- The server and htwicket listen only on loopback; nginx listens on loopback
  and the detected LAN address on port `18100`, not on `0.0.0.0`.
- nginx sends CSP, `X-Content-Type-Options`, `X-Frame-Options` and
  `Referrer-Policy` response headers. htwicket cookies are `HttpOnly` and
  `SameSite=Lax`.
- The web UI is plain HTTP on the LAN. Use a TLS-terminating reverse proxy
  before exposing it to untrusted networks, and set
  `insecure_cookies = false` in `etc/htwicket.toml` when TLS is used.
- The user is responsible for accounts, uploaded media, reverse proxy
  configuration and network exposure.

## 6. Third-party services and API disclosure

The package does not call third-party APIs, does not include analytics or
telemetry, and does not configure external cloud services. The following
interactions can occur when the package is installed or used:

| Service / endpoint | When it is contacted | Data sent | Destination / region |
|---|---|---|---|
| Operating system package repositories | During installation or dependency resolution by the platform package manager (not by the application at runtime) | Standard package manager request metadata | The configured OS mirror |
| Browsers of the user's collaborators | A user or collaborator opens the Clapshot web UI | Account credentials, media uploads, comments and other board data exchanged with the NAS | The NAS address configured by the user and the collaborator's own network |
| User-configured reverse proxy | The user publishes the web UI through that component | HTTP requests and authentication data handled by the user's proxy | The proxy configuration chosen by the user |

Media transcoding and thumbnailing run locally with the system ffmpeg and the
bundled MediaInfo runtime. No media or metadata is sent to an external
service by default. The package does not sell, rent or share application data.

## 7. Data sharing

The package does not sell, rent, or share application data. Data is shared
only with users the owner invites through the application's accounts or with
components the user configures, such as a reverse proxy.

## 8. Changes to this policy

Material changes will be published in this repository and noted in the
application release notes.

## 9. License notices and attribution

- Clapshot server and client are licensed under the GNU General Public License
  v2.0 (GPL-2.0). Source: <https://github.com/elonen/clapshot> (v0.12.1).
- basic_folders organizer is licensed under the MIT License. Full text in
  `LICENSE.organizer`.
- htwicket is licensed under MIT OR Apache-2.0. Full texts in
  `LICENSE.htwicket.MIT` and `LICENSE.htwicket.Apache-2.0`.
- The bundled MediaInfo runtime is MediaInfo/libmediainfo BSD-2-Clause,
  ZenLib/tinyxml2 Zlib and libmms LGPL-2+. See `THIRD-PARTY-NOTICES.md` and the
  `licenses/` directory in the package.
- The TOS integration files in this repository are provided for the TOS
  packaging of the upstream application. Clapshot and its name and logo remain
  subject to the upstream project's terms. This package is an independent
  integration and is not affiliated with or endorsed by the upstream project.

## 10. Contact

Publisher: Lesmor

Issues and privacy questions:

<https://github.com/untank/tos-clapshot/issues>
