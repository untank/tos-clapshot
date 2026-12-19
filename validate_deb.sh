#!/bin/bash
# Static validation for the Clapshot TOS deb package.
set -euo pipefail

DEB="${1:-}"
[ -n "$DEB" ] && [ -f "$DEB" ] || { echo "usage: $0 <package.deb>" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

dpkg-deb -e "$DEB" "$TMP/control"
dpkg-deb -x "$DEB" "$TMP/root"
CTRL="$TMP/control/control"
ROOT="$TMP/root/usr/local/clapshot"

fail() { echo "VALIDATE FAIL: $*" >&2; exit 1; }
ok() { echo "  OK: $*"; }

echo "== control =="
grep -q '^Package: clapshot$' "$CTRL" || fail "control Package"
grep -q '^Architecture: amd64$\|^Architecture: arm64$' "$CTRL" || fail "control Architecture"
grep -q '^Depends:.*ffmpeg' "$CTRL" || fail "control Depends ffmpeg"
if grep -q '^Depends:.*mediainfo' "$CTRL"; then
    fail "control must not depend on system mediainfo (bundled instead)"
fi
grep -q '^Depends:.*nginx' "$CTRL" || fail "control Depends nginx"
grep -q '^Installed-Size:' "$CTRL" || fail "control Installed-Size"
[ -s "$TMP/control/md5sums" ] || fail "missing md5sums"
ok "control fields"

echo "== required files =="
for f in config.ini clapshot.lang images/icons/clapshot.svg \
         init.d/clapshot.service start.sh bin/clapshot-server bin/htwicket \
         bin/run-with-conf.sh organizer/pyvenv.cfg \
         organizer/bin/clapshot-organizer-basic-folders \
         server/scripts/clapshot-transcode server/scripts/clapshot-thumbnail \
         server/scripts/clapshot-transcode-decision \
         etc/nginx.conf etc/htwicket.toml webui.bz2 \
         bin/mediainfo mediainfo/bin/mediainfo \
         licenses/THIRD-PARTY-NOTICES.md; do
    [ -e "$ROOT/$f" ] || fail "missing $f"
done
ok "payload files"

echo "== config.ini =="
python3 - "$ROOT/config.ini" <<'PY'
import json, sys
c = json.load(open(sys.argv[1], encoding='utf-8'))
assert c['id'] == 'clapshot', c['id']
assert '+' not in c['version'], c['version']
assert c['version'].startswith('0.12.1.'), c['version']
assert c['application_type'] == 'deb', c['application_type']
assert c['system_id'] == 'clapshot', c['system_id']
assert c['package'] == 'clapshot', c['package']
assert c['user'] == 'clapshot', c['user']
assert c['group'] == 'clapshot', c['group']
assert c['platform'] in ('x86_64', 'aarch64'), c['platform']
assert c['icon'] == '/images/icons/clapshot.svg', c['icon']
assert c['path'].startswith('http://${ip}:'), c['path']
print('  OK: config.ini')
PY

echo "== language =="
python3 - "$ROOT/clapshot.lang" <<'PY'
import configparser, sys
expected = ['zh-cn','zh-hk','en-us','ko-kr','ja-jp','de-de','fr-fr','it-it',
            'es-es','hu-hu','pl-pl','tr-tr','ru-ru','pt-pt','cs-cz','da-dk',
            'nl-nl','nb-no','sv-se','el-gr','ro-ro','th-th','vi-vn','id-id',
            'ar-sa','he-il']
raw = open(sys.argv[1], 'rb').read()
assert not raw.startswith(b'\xef\xbb\xbf'), 'BOM'
assert b'\r\n' not in raw, 'CRLF'
cp = configparser.ConfigParser(interpolation=None, strict=False)
cp.read_string(raw.decode('utf-8'))
missing = [s for s in expected if s not in cp.sections()]
assert not missing, missing
def clean(v):
    return (v or '').strip().strip('"').strip("'").strip()

for s in cp.sections():
    for k in ('name', 'auth', 'descript'):
        assert clean(cp.get(s, k, fallback='')), (s, k)
    assert clean(cp.get(s, 'auth', fallback='')) == 'Lesmor', (s, 'auth')
assert ';' not in raw.decode('utf-8'), 'half-width semicolon'
print(f'  OK: lang ({len(cp.sections())} sections)')
PY

echo "== icon =="
python3 - "$ROOT/images/icons/clapshot.svg" <<'PY'
import sys, xml.etree.ElementTree as ET
raw = open(sys.argv[1], 'rb').read()
assert len(raw) <= 50 * 1024, len(raw)
assert b'<!DOCTYPE' not in raw.upper() and b'<!ENTITY' not in raw.upper()
root = ET.fromstring(raw)
for e in root.iter():
    if isinstance(e.tag, str):
        local = e.tag.rsplit('}', 1)[-1].lower()
        assert local not in {'script','foreignobject','iframe','object','embed'}, local
    for k, v in e.attrib.items():
        lk = k.rsplit('}', 1)[-1].lower()
        assert not lk.startswith('on'), k
        assert not (lk == 'href' and v.strip().lower().split(':', 1)[0] in
                    {'javascript','vbscript','file','ftp','about','blob'}), v
print(f'  OK: icon ({len(raw)} bytes)')
PY

echo "== ELF architecture =="
PLATFORM="$(python3 - "$ROOT/config.ini" <<'PY'
import json, sys
print(json.load(open(sys.argv[1]))['platform'])
PY
)"
case "$PLATFORM" in
    x86_64) EXPECT='x86-64' ;;
    aarch64) EXPECT='ARM aarch64' ;;
    *) fail "unknown platform $PLATFORM" ;;
esac
for bin in bin/clapshot-server bin/htwicket; do
    file "$ROOT/$bin" | grep -q "$EXPECT" || fail "$bin is not $EXPECT"
done
ok "binaries are $EXPECT"

echo "== organizer venv =="
[ -L "$ROOT/organizer/bin/python" ] || fail "organizer/bin/python is not a symlink"
readlink "$ROOT/organizer/bin/python" | grep -q 'python3' || fail "organizer python target"
grep -q '^home = ' "$ROOT/organizer/pyvenv.cfg" || fail "pyvenv.cfg home"
[ -d "$ROOT/organizer/lib/python3.10/site-packages/organizer" ] || fail "organizer package"
[ -d "$ROOT/organizer/lib/python3.10/site-packages/clapshot_grpc" ] || fail "clapshot_grpc package"
head -n 1 "$ROOT/organizer/bin/clapshot-organizer-basic-folders" | grep -q '^#!/usr/local/clapshot/organizer/bin/python' || fail "organizer shebang"
ok "organizer venv"

echo "== no bytecode =="
BYTECODE="$(find "$ROOT" \( -type d -name '__pycache__' \) -o \( -type f -name '*.pyc' \) -print -quit)"
[ -z "$BYTECODE" ] || fail "bytecode cache found: $BYTECODE"
ok "no __pycache__/*.pyc"

echo "== webui =="
[ -f "$ROOT/webui.bz2" ] || fail "webui.bz2 missing"
[ ! -e "$ROOT/webui" ] || fail "raw webui/ directory must not be in the package"
[ ! -e "$ROOT/webui.tar.xz" ] || fail "legacy webui.tar.xz must not be in the package"
[ "$(head -c 3 "$ROOT/webui.bz2")" = "BZh" ] || fail "webui.bz2 is not a bzip2 archive"
python3 - "$ROOT/webui.bz2" "$TMP/webui.list" <<'PY' || fail "webui archive check failed"
import sys, tarfile
with tarfile.open(sys.argv[1], "r:bz2") as tf:
    names = tf.getnames()
open(sys.argv[2], "w").write("\n".join(names) + "\n")
if "index.html" not in names:
    raise SystemExit("webui index.html missing")
if not any(n == "assets" or n.startswith("assets/") for n in names):
    raise SystemExit("webui assets missing")
PY
ok "webui.bz2"

echo "== unit =="
grep -q '^User=clapshot$' "$ROOT/init.d/clapshot.service" || fail "unit User"
grep -q '^ExecStart=/bin/bash /usr/local/clapshot/start.sh$' "$ROOT/init.d/clapshot.service" || fail "unit ExecStart"
ok "unit"

echo "VALIDATE PASS: $DEB"
dpkg-deb --info "$DEB" | sed -n '1,12p'
