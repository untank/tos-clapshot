Package: @PACKAGE@
Version: @VERSION@
Architecture: @ARCH@
Section: utils
Priority: optional
Maintainer: Lesmor <untank@users.noreply.github.com>
Depends: systemd, ffmpeg, mediainfo, python3 (>= 3.10), libsqlite3-0, jq, logrotate, psmisc, nginx
Description: Clapshot collaborative video review server for TOS 7
 Clapshot is a web-based collaborative video review tool with
 frame-accurate comments, folders, uploads and ffmpeg transcoding.
 This package runs the Clapshot server, client, basic_folders
 organizer, htwicket login gateway and a private nginx instance.
