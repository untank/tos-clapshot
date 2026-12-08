# Third-party notices

This package bundles the following components. Full license texts are included
in `usr/local/clapshot/licenses/`.

## Clapshot server and client

- License: GPL-2.0
- Source: https://github.com/elonen/clapshot (tag `v0.12.1`)
- License text: `LICENSE`

## htwicket

- License: MIT OR Apache-2.0
- Source: https://github.com/elonen/htwicket (tag `v0.1.3`)
- License texts: `LICENSE.htwicket.MIT`, `LICENSE.htwicket.Apache-2.0`

## basic_folders organizer

- License: MIT
- Source: https://github.com/elonen/clapshot (tag `v0.12.1`), rebuilt for
  Python 3.10 for this package.
- License text: `LICENSE.organizer`

## MediaInfo runtime (bundled)

The package bundles MediaInfo 22.03 and its runtime libraries so that it works
on a stock TOS installation without the `mediainfo` system package.

| Component | Version | License | Source |
|---|---|---|---|
| mediainfo | 22.03-1 | BSD-2-Clause | https://mediaarea.net/MediaInfo |
| libmediainfo0v5 | 21.09+dfsg-4 | BSD-2-Clause | https://mediaarea.net/MediaInfo |
| libzen0v5 | 0.4.39-1 | Zlib | https://mediaarea.net/ZenLib |
| libtinyxml2-9 | 9.0.0+dfsg-3 | Zlib | https://github.com/leethomason/tinyxml2 |
| libmms0 | 0.6.4-3 | LGPL-2+ | https://sourceforge.net/projects/libmms/ |

The binaries and shared libraries are taken unmodified from the Ubuntu 22.04
(jammy) packages. Their Debian copyright files are included in
`usr/local/clapshot/licenses/`.

libmms is licensed under LGPL-2 or later. Its complete corresponding source is
available from the Ubuntu source package `libmms` (version `0.6.4-3`), and from
the upstream project above. The library is dynamically linked and loaded only
by the bundled MediaInfo runtime.
