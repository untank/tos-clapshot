#!/bin/bash
# Fetch the pinned Ubuntu 22.04 (jammy) MediaInfo runtime and libraries used by
# the TOS 7 package. TOS 7 is Ubuntu 22.04 based, so these are the same builds
# the stock platform would have shipped if MediaInfo were preinstalled.
#
# The files are extracted into payload/<platform>/mediainfo/ and a small
# wrapper is written to payload/<platform>/bin/mediainfo. The wrapper puts the
# bundled libraries first in LD_LIBRARY_PATH, so the application does not need
# a system mediainfo package.
#
# Usage: ./prepare-mediainfo.sh x86_64|aarch64
set -euo pipefail
cd "$(dirname "$0")"

PLATFORM="${1:-}"
case "$PLATFORM" in
    x86_64|amd64)  PLATFORM="x86_64";  ARCH="amd64"; TRIPLET="x86_64-linux-gnu"  ; BASE="http://archive.ubuntu.com/ubuntu/pool/universe" ;;
    aarch64|arm64) PLATFORM="aarch64"; ARCH="arm64"; TRIPLET="aarch64-linux-gnu"; BASE="http://ports.ubuntu.com/ubuntu-ports/pool/universe" ;;
    *) echo "usage: $0 x86_64|aarch64" >&2; exit 2 ;;
esac

# Pinned package set (Ubuntu 22.04 jammy). Keep URLs and SHA-256 together.
PKGS=(
    "m/mediainfo/mediainfo_22.03-1_${ARCH}.deb"
    "libm/libmediainfo/libmediainfo0v5_21.09+dfsg-4_${ARCH}.deb"
    "libz/libzen/libzen0v5_0.4.39-1_${ARCH}.deb"
    "t/tinyxml2/libtinyxml2-9_9.0.0+dfsg-3_${ARCH}.deb"
    "libm/libmms/libmms0_0.6.4-3_${ARCH}.deb"
)
declare -A SHA256
if [ "$ARCH" = "amd64" ]; then
    SHA256["mediainfo_22.03-1_amd64.deb"]="d3bd22153a5dd33acbb183d2c412b4117714aacaa67536b992115d382cea8ee1"
    SHA256["libmediainfo0v5_21.09+dfsg-4_amd64.deb"]="4a210f0b8f008783bbaddccb9b7cad76012ed24ec5fd2ba3e57ac12ff5a58d9f"
    SHA256["libzen0v5_0.4.39-1_amd64.deb"]="be738df744d04958d9a7a43ebf3470fbffdf32297a42ddb73c6d4bb934114f10"
    SHA256["libtinyxml2-9_9.0.0+dfsg-3_amd64.deb"]="0d6cbec420cb9be6fee7dc059c29f3bdf2f3772397c25f02b8c804a535164c2d"
    SHA256["libmms0_0.6.4-3_amd64.deb"]="f85ee809d0278d2d014a92806574227664f0ad8d141565ca84d08af5b2fc23e5"
else
    SHA256["mediainfo_22.03-1_arm64.deb"]="724a30b2f485f61ea35a5aaf7fd6dad63ef96df7b4a50d2b1e590a3e59183807"
    SHA256["libmediainfo0v5_21.09+dfsg-4_arm64.deb"]="bb65f97d17e718f05ceb7cca252090be54c55185127ef304c2fc23578d6d26d3"
    SHA256["libzen0v5_0.4.39-1_arm64.deb"]="9b5bd31ae23058a4b78f8a0f3a3999ecef5b1e26a272139798589ad8c5f8073b"
    SHA256["libtinyxml2-9_9.0.0+dfsg-3_arm64.deb"]="0c915575d956fce5e0e817a5643363f68cff53d3023fe496c368ce80ea4e3d60"
    SHA256["libmms0_0.6.4-3_arm64.deb"]="649aa798e3a7474910828a1fc44bd4897af899812870f5b8075a09159180c581"
fi

for c in curl dpkg-deb tar sha256sum; do
    command -v "$c" >/dev/null 2>&1 || { echo "missing command: $c" >&2; exit 1; }
done

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/pkgs" "$TMP/x"

for rel in "${PKGS[@]}"; do
    name="$(basename "$rel")"
    url="${BASE}/${rel}"
    echo ">>> ${name}"
    curl -fsSL --retry 3 -o "$TMP/pkgs/$name" "$url"
    printf '%s  %s\n' "${SHA256[$name]}" "$TMP/pkgs/$name" | sha256sum -c -
    mkdir -p "$TMP/x/$name"
    dpkg-deb -x "$TMP/pkgs/$name" "$TMP/x/$name"
done

DEST="payload/${PLATFORM}/mediainfo"
rm -rf "$DEST"
mkdir -p "$DEST/bin" "$DEST/lib" "$DEST/licenses"

cp -f "$TMP/x/mediainfo_22.03-1_${ARCH}.deb/usr/bin/mediainfo" "$DEST/bin/mediainfo"
cp -aL "$TMP/x/libmediainfo0v5_21.09+dfsg-4_${ARCH}.deb/usr/lib/${TRIPLET}"/libmediainfo.so.0* "$DEST/lib/"
cp -aL "$TMP/x/libzen0v5_0.4.39-1_${ARCH}.deb/usr/lib/${TRIPLET}"/libzen.so.0* "$DEST/lib/"
cp -aL "$TMP/x/libtinyxml2-9_9.0.0+dfsg-3_${ARCH}.deb/usr/lib/${TRIPLET}"/libtinyxml2.so.9* "$DEST/lib/"
cp -aL "$TMP/x/libmms0_0.6.4-3_${ARCH}.deb/usr/lib/${TRIPLET}"/libmms.so.0* "$DEST/lib/"

for pkgdir in "$TMP/x"/*; do
    docdir="$(find "$pkgdir/usr/share/doc" -maxdepth 1 -mindepth 1 -type d | head -n 1)"
    [ -n "$docdir" ] || continue
    cp -Lf "$docdir/copyright" "$DEST/licenses/$(basename "$docdir").copyright"
done

mkdir -p "payload/${PLATFORM}/bin"
cat > "payload/${PLATFORM}/bin/mediainfo" <<'EOF'
#!/bin/sh
# Use the MediaInfo runtime bundled in /usr/local/clapshot/mediainfo. The system
# package is not required on a stock TOS installation.
DIR=/usr/local/clapshot/mediainfo
LD_LIBRARY_PATH="$DIR/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH
exec "$DIR/bin/mediainfo" "$@"
EOF
chmod 755 "payload/${PLATFORM}/bin/mediainfo" "$DEST/bin/mediainfo"

echo ">>> MediaInfo ready for ${PLATFORM}"
echo "    wrapper: payload/${PLATFORM}/bin/mediainfo"
echo "    runtime: $DEST"
