#!/bin/bash
# Build the TOS 7 Clapshot deb package for one architecture.
#
# Usage: ./build_deb.sh x86_64|aarch64
set -euo pipefail
cd "$(dirname "$0")"

die() { echo "ERROR: $*" >&2; exit 1; }

PLATFORM_ARG="${1:-x86_64}"
case "$PLATFORM_ARG" in
    x86_64|amd64) PLATFORM="x86_64"; DEB_ARCH="amd64" ;;
    aarch64|arm64) PLATFORM="aarch64"; DEB_ARCH="arm64" ;;
    *) die "unsupported architecture: $PLATFORM_ARG (use x86_64 or aarch64)" ;;
esac

APP_DIR="$PWD/app"
PAYLOAD_DIR="$PWD/payload"
DEBIAN_DIR="$PWD/DEBIAN"
DIST_DIR="$PWD/dist"
BUILD_DIR="$PWD/build/$PLATFORM"
STAGING="$BUILD_DIR/staging"

for d in "$APP_DIR" "$PAYLOAD_DIR" "$DEBIAN_DIR"; do
    [ -d "$d" ] || die "missing directory: $d"
done

command -v python3 >/dev/null 2>&1 || die "python3 is required"
command -v dpkg-deb >/dev/null 2>&1 || die "dpkg-deb is required"

mapfile -t CFG < <(python3 - "$APP_DIR/config.ini" <<'PY'
import json, sys
c = json.load(open(sys.argv[1], encoding='utf-8'))
for k in ['id', 'version', 'system_id', 'package', 'user', 'group', 'application_type', 'open_path', 'icon']:
    print(str(c.get(k, '')))
PY
)
APPID="${CFG[0]:-}"
VERSION="${CFG[1]:-}"
SYSTEM_ID="${CFG[2]:-}"
PACKAGE="${CFG[3]:-}"
APP_USER="${CFG[4]:-}"
APP_GROUP="${CFG[5]:-}"
APP_TYPE="${CFG[6]:-}"
OPEN_PATH="${CFG[7]:-}"
ICON="${CFG[8]:-}"

[ -n "$APPID" ] || die "config.ini: id is empty"
[ -n "$VERSION" ] || die "config.ini: version is empty"
[ -n "$SYSTEM_ID" ] || die "config.ini: system_id is empty"
[ -n "$PACKAGE" ] || die "config.ini: package is empty"
[ -n "$APP_USER" ] || die "config.ini: user is empty"
[ -n "$ICON" ] || die "config.ini: icon is empty"
[[ "$APPID" =~ ^[a-z][a-z0-9-]{0,49}$ ]] || die "config.ini: invalid id '$APPID'"
case "$APPID" in tos*) die "config.ini: id must not start with 'tos'" ;; esac

[ "$APP_TYPE" = "deb" ] || die "config.ini: application_type must be 'deb'"
[ "$(echo "$OPEN_PATH" | tr '[:upper:]' '[:lower:]')" = "true" ] || die "config.ini: open_path must be true"

[ -f "$APP_DIR/$APPID.lang" ] || die "missing app/$APPID.lang"
[ -f "$APP_DIR/init.d/$SYSTEM_ID.service" ] || die "missing app/init.d/$SYSTEM_ID.service"
[ -f "$APP_DIR/${ICON#/}" ] || die "missing app/${ICON#/}"
[ -f "$PAYLOAD_DIR/common/start.sh" ] || die "missing payload/common/start.sh"
[ -f "$PAYLOAD_DIR/common/etc/nginx.conf" ] || die "missing payload/common/etc/nginx.conf"
[ -f "$PAYLOAD_DIR/common/etc/htwicket.toml" ] || die "missing payload/common/etc/htwicket.toml"
[ -f "$PAYLOAD_DIR/common/webui/index.html" ] || die "missing payload/common/webui/index.html"
[ -x "$PAYLOAD_DIR/$PLATFORM/bin/clapshot-server" ] || die "missing payload/$PLATFORM/bin/clapshot-server"
[ -x "$PAYLOAD_DIR/$PLATFORM/bin/htwicket" ] || die "missing payload/$PLATFORM/bin/htwicket"
[ -x "$PAYLOAD_DIR/$PLATFORM/organizer/bin/python" ] || die "missing payload/$PLATFORM/organizer/bin/python"
[ -x "$PAYLOAD_DIR/$PLATFORM/organizer/bin/clapshot-organizer-basic-folders" ] || die "missing organizer console script"

rm -rf "$BUILD_DIR"
mkdir -p "$STAGING/DEBIAN" "$STAGING/usr/local/$APPID" "$DIST_DIR"
DEST="$STAGING/usr/local/$APPID"

# Common payload (start script, nginx/htwicket configs, server scripts, client).
cp -a "$PAYLOAD_DIR/common/." "$DEST/"
# Architecture-specific payload (server, htwicket, organizer venv).
cp -a "$PAYLOAD_DIR/$PLATFORM/." "$DEST/"
# TOS app metadata.
cp -f "$APP_DIR/config.ini" "$DEST/config.ini"
cp -f "$APP_DIR/$APPID.lang" "$DEST/$APPID.lang"
mkdir -p "$DEST/images/icons" "$DEST/init.d"
cp -f "$APP_DIR/${ICON#/}" "$DEST/${ICON#/}"
cp -f "$APP_DIR/init.d/$SYSTEM_ID.service" "$DEST/init.d/$SYSTEM_ID.service"

# Pack the SPA for postinst extraction (TOS deb app convention).
[ -d "$DEST/webui" ] || die "missing staged webui directory"
tar -cJf "$DEST/webui.bz2" -C "$DEST/webui" .
rm -rf "$DEST/webui"

# Remove Python bytecode caches and normalize executable bits.
find "$DEST" -type d -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true
find "$DEST" -type f \( -name '*.pyc' -o -name '*.pyo' \) -delete 2>/dev/null || true
chmod 755 "$DEST/start.sh" "$DEST/bin/run-with-conf.sh" \
          "$DEST/bin/clapshot-server" "$DEST/bin/htwicket" \
          "$DEST/organizer/bin/clapshot-organizer-basic-folders"
chmod 755 "$DEST/server/scripts/clapshot-transcode" \
          "$DEST/server/scripts/clapshot-thumbnail" \
          "$DEST/server/scripts/clapshot-transcode-decision" 2>/dev/null || true

# Force the platform field to the architecture being built.
python3 - "$DEST/config.ini" "$PLATFORM" <<'PY'
import json, sys
path, platform = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as f:
    c = json.load(f)
c['platform'] = platform
with open(path, 'w', encoding='utf-8') as f:
    json.dump(c, f, ensure_ascii=False, indent=2)
    f.write('\n')
PY

# Render DEBIAN control and maintainer scripts.
sed -e "s|@PACKAGE@|${PACKAGE}|g" \
    -e "s|@VERSION@|${VERSION}|g" \
    -e "s|@ARCH@|${DEB_ARCH}|g" \
    "$DEBIAN_DIR/control.tpl" > "$STAGING/DEBIAN/control"
for script in preinst postinst prerm postrm; do
    [ -f "$DEBIAN_DIR/$script" ] || die "missing $DEBIAN_DIR/$script"
    sed -e "s|@APPID@|${APPID}|g" \
        -e "s|@SYSTEM_ID@|${SYSTEM_ID}|g" \
        -e "s|@USER@|${APP_USER}|g" \
        -e "s|@GROUP@|${APP_GROUP}|g" \
        -e "s|@PACKAGE@|${PACKAGE}|g" \
        -e "s|@VERSION@|${VERSION}|g" \
        -e "s|@ARCH@|${DEB_ARCH}|g" \
        "$DEBIAN_DIR/$script" > "$STAGING/DEBIAN/$script"
    chmod 755 "$STAGING/DEBIAN/$script"
done

# Reject CRLF/BOM in machine-read text files.
while IFS= read -r -d '' f; do
    case "$f" in
        *.sh|*.py|*.ini|*.lang|*.service|*.conf|*.toml|*/DEBIAN/preinst|*/DEBIAN/postinst|*/DEBIAN/prerm|*/DEBIAN/postrm|*/DEBIAN/control)
            sed -i 's/\r$//' "$f"
            if [ "$(head -c 3 "$f" | od -An -tx1 | tr -d ' \n')" = "efbbbf" ]; then
                die "UTF-8 BOM found in $f"
            fi
            ;;
    esac
done < <(find "$STAGING" -type f -print0)

# Required payload checks.
[ -f "$DEST/config.ini" ] || die "missing $DEST/config.ini"
[ -f "$DEST/$APPID.lang" ] || die "missing $DEST/$APPID.lang"
[ -f "$DEST/${ICON#/}" ] || die "missing $DEST/${ICON#/}"
[ -f "$DEST/init.d/$SYSTEM_ID.service" ] || die "missing unit"
[ -f "$DEST/webui.bz2" ] || die "missing webui.bz2"
[ -f "$DEST/organizer/pyvenv.cfg" ] || die "missing organizer pyvenv.cfg"

OUTPUT="$DIST_DIR/${APPID}_${PLATFORM}.deb"
dpkg-deb --build --root-owner-group "$STAGING" "$OUTPUT" >/dev/null
echo ">>> Package complete: $OUTPUT"
if [ -x "$PWD/validate_deb.sh" ] && [ "${SKIP_VALIDATE:-0}" != "1" ]; then
    "$PWD/validate_deb.sh" "$OUTPUT"
fi
