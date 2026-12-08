#!/bin/bash
# Fetch and unpack the Clapshot/htwicket payloads and the Python 3.10 organizer
# venv for one architecture. Run this before ./build_deb.sh.
#
# Usage: ./prepare-payload.sh x86_64|aarch64
set -euo pipefail
cd "$(dirname "$0")"

PLATFORM="${1:-}"
case "$PLATFORM" in
    x86_64|amd64) PLATFORM="x86_64"; DEB_ARCH="amd64" ;;
    aarch64|arm64) PLATFORM="aarch64"; DEB_ARCH="arm64" ;;
    *) echo "usage: $0 x86_64|aarch64" >&2; exit 2 ;;
esac

CLAPSHOT_TAG="${CLAPSHOT_TAG:-v0.12.1}"
CLAPSHOT_BASE="https://github.com/elonen/clapshot/releases/download/${CLAPSHOT_TAG}"
HTWICKET_TAG="${HTWICKET_TAG:-v0.1.3}"
HTWICKET_BASE="https://github.com/elonen/htwicket/releases/download/${HTWICKET_TAG}"
RELEASE_TAG="${RELEASE_TAG:-v0.12.1-5}"
ORGANIZER_URL="https://github.com/untank/tos-clapshot/releases/download/${RELEASE_TAG}/clapshot-organizer-py310-${PLATFORM}.tar.gz"

for c in curl dpkg-deb tar; do
    command -v "$c" >/dev/null 2>&1 || { echo "missing command: $c" >&2; exit 1; }
done

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "payload/${PLATFORM}/bin" "payload/${PLATFORM}/organizer" \
         payload/common/bin payload/common/server/scripts

echo ">>> Clapshot server ${CLAPSHOT_TAG} (${DEB_ARCH})"
curl -fL --retry 3 -o "$TMP/server.deb" \
    "${CLAPSHOT_BASE}/clapshot-server_0.12.1-1_bookworm_${DEB_ARCH}.deb"
dpkg-deb -x "$TMP/server.deb" "$TMP/server"
cp -f "$TMP/server/usr/bin/clapshot-server" "payload/${PLATFORM}/bin/clapshot-server"
if [ ! -f payload/common/bin/run-with-conf.sh ]; then
    cp -f "$TMP/server/usr/share/clapshot-server/run-with-conf.sh" payload/common/bin/
fi
if [ ! -f payload/common/server/scripts/clapshot-transcode ]; then
    cp -a "$TMP/server/usr/share/clapshot-server/scripts/." payload/common/server/scripts/
fi

echo ">>> Clapshot client ${CLAPSHOT_TAG} (all)"
curl -fL --retry 3 -o "$TMP/client.deb" \
    "${CLAPSHOT_BASE}/clapshot-client_0.12.1_bookworm_all.deb"
dpkg-deb -x "$TMP/client.deb" "$TMP/client"
if [ ! -f payload/common/webui/index.html ]; then
    mkdir -p payload/common/webui
    cp -a "$TMP/client/usr/share/clapshot-client/www/." payload/common/webui/
    rm -f payload/common/webui/clapshot_client.conf.json payload/common/webui/clapshot-logo.ai
fi

echo ">>> htwicket ${HTWICKET_TAG} (${DEB_ARCH})"
curl -fL --retry 3 -o "$TMP/htwicket.deb" \
    "${HTWICKET_BASE}/htwicket_0.1.3-1_bookworm_${DEB_ARCH}.deb"
dpkg-deb -x "$TMP/htwicket.deb" "$TMP/htwicket"
cp -f "$TMP/htwicket/usr/bin/htwicket" "payload/${PLATFORM}/bin/htwicket"

echo ">>> organizer venv (Python 3.10, ${PLATFORM})"
curl -fL --retry 3 -o "$TMP/organizer.tar.gz" "$ORGANIZER_URL"
rm -rf "payload/${PLATFORM}/organizer"
tar -xzf "$TMP/organizer.tar.gz" -C "$TMP"
[ -d "$TMP/venv" ] || { echo "organizer archive does not contain venv/" >&2; exit 1; }
mv "$TMP/venv" "payload/${PLATFORM}/organizer"

# Apply the SQLite concurrency and error-formatting fixes to the organizer's
# installed clapshot_grpc package. These are kept as files so the patch is
# reproducible when the organizer venv is rebuilt.
cp -f patches/clapshot_grpc/connect.py patches/clapshot_grpc/errors.py \
    "payload/${PLATFORM}/organizer/lib/python3.10/site-packages/clapshot_grpc/"

chmod 755 "payload/${PLATFORM}/bin/clapshot-server" \
          "payload/${PLATFORM}/bin/htwicket" \
          "payload/${PLATFORM}/organizer/bin/clapshot-organizer-basic-folders" \
          payload/common/bin/run-with-conf.sh \
          payload/common/server/scripts/clapshot-transcode \
          payload/common/server/scripts/clapshot-thumbnail \
          payload/common/server/scripts/clapshot-transcode-decision 2>/dev/null || true

if [ ! -x "payload/${PLATFORM}/bin/mediainfo" ]; then
    "$PWD/prepare-mediainfo.sh" "$PLATFORM"
fi

echo ">>> Payload ready for ${PLATFORM}"
echo "    ./build_deb.sh ${PLATFORM}"
