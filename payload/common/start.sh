#!/bin/bash
set -u
umask 077

APP_ROOT=/usr/local/clapshot
DATA_DIR="$APP_ROOT/data"
HTW_DATA="$DATA_DIR/htwicket"
export PATH="$APP_ROOT/bin:$APP_ROOT/organizer/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
export HOME="$APP_ROOT"

log() {
    echo "clapshot-start: $*" >&2
}

mkdir -p "$DATA_DIR" "$HTW_DATA" "$HTW_DATA/state" \
         "$DATA_DIR/videos" "$DATA_DIR/thumbnails" "$DATA_DIR/incoming" \
         "$APP_ROOT/logs" "$APP_ROOT/run" \
         "$APP_ROOT/tmp/client_body" "$APP_ROOT/tmp/proxy" \
         "$APP_ROOT/tmp/fastcgi" "$APP_ROOT/tmp/uwsgi" "$APP_ROOT/tmp/scgi" 2>/dev/null || true
chmod 700 "$DATA_DIR" "$HTW_DATA" "$HTW_DATA/state" "$DATA_DIR/videos" \
          "$DATA_DIR/thumbnails" "$DATA_DIR/incoming" "$APP_ROOT/logs" \
          "$APP_ROOT/run" "$APP_ROOT/tmp" 2>/dev/null || true
find "$DATA_DIR" -maxdepth 1 -type f -name '*.sqlite*' -exec chmod 600 {} + 2>/dev/null || true
find "$APP_ROOT/logs" -type f -exec chmod 600 {} + 2>/dev/null || true

IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit }}')
if [ -z "${IP:-}" ]; then
    IP=$(hostname -I 2>/dev/null | awk '{print $1}')
fi
if [ -z "${IP:-}" ]; then
    IP=127.0.0.1
fi
URL_BASE="http://${IP}:18100"

cat > "$DATA_DIR/clapshot_client.conf.json" <<EOF
{
    "ws_url": "ws://${IP}:18100/api/ws",
    "upload_url": "http://${IP}:18100/api/upload",
    "user_menu_extra_items": [
        { "label": "Logout", "type": "url", "data": "/htwicket/logout" }
    ],
    "user_menu_show_basic_auth_logout": false,
    "logo_url": "clapshot-logo.svg",
    "app_title": "Clapshot",
    "default_locale": "en",
    "supported_locales": ["en", "fr", "fi", "zh"],
    "enable_mediabunny": true
}
EOF

if [ ! -s "$HTW_DATA/.htpasswd" ]; then
    mkdir -p "$HTW_DATA/state"
    touch "$HTW_DATA/.htpasswd" 2>/dev/null || true
    chmod 600 "$HTW_DATA/.htpasswd" 2>/dev/null || true
    if [ ! -s "$HTW_DATA/sidecar.toml" ]; then
        printf '[users."admin"]\nis_admin = true\n' > "$HTW_DATA/sidecar.toml"
    fi
    if [ -x "$APP_ROOT/bin/htwicket" ]; then
        OUT=$("$APP_ROOT/bin/htwicket" --config "$APP_ROOT/etc/htwicket.toml" \
              user add admin --if-missing --random 2>&1) || true
        ADMIN_PW=$(printf '%s\n' "$OUT" | sed -n 's/^generated password: *//p' | head -n 1)
        if [ -n "$ADMIN_PW" ]; then
            printf '%s\n' "$ADMIN_PW" > "$HTW_DATA/initial_admin_password"
            chmod 600 "$HTW_DATA/initial_admin_password" 2>/dev/null || true
            log "initial admin user 'admin' created"
            log "initial admin password stored in $HTW_DATA/initial_admin_password (0600); not written to the journal"
        else
            log "initial admin user 'admin' already exists or no password was generated"
        fi
        unset OUT ADMIN_PW
    fi
fi

cat > "$APP_ROOT/run/clapshot-server.conf" <<EOF
[general]
url-base = ${URL_BASE}
data-dir = ${DATA_DIR}
host = 127.0.0.1
port = 8095
org-cmd = ${APP_ROOT}/organizer/bin/clapshot-organizer-basic-folders
transcode-script = ${APP_ROOT}/server/scripts/clapshot-transcode
thumbnail-script = ${APP_ROOT}/server/scripts/clapshot-thumbnail
transcode-decision-script = ${APP_ROOT}/server/scripts/clapshot-transcode-decision
migrate = true
log = ${APP_ROOT}/logs/clapshot.log
EOF

if [ ! -x /usr/sbin/nginx ]; then
    log "nginx binary not found at /usr/sbin/nginx"
    exit 1
fi

# Listen on loopback (health checks) and the detected LAN address only. Do not
# bind 0.0.0.0: the platform opens the UI through the NAS LAN address.
NGINX_CONF="$APP_ROOT/run/nginx.conf"
if [ "$IP" = "127.0.0.1" ]; then
    EXTRA_LISTEN=""
else
    EXTRA_LISTEN="listen ${IP}:18100;"
fi
sed "s|@EXTRA_LISTEN@|${EXTRA_LISTEN}|" "$APP_ROOT/etc/nginx.conf" > "$NGINX_CONF"
chmod 600 "$NGINX_CONF" 2>/dev/null || true

if ! /usr/sbin/nginx -t -c "$NGINX_CONF" 2>>"$APP_ROOT/logs/nginx-error.log"; then
    log "nginx configuration test failed"
    exit 1
fi
log "Web UI listening on http://${IP}:18100 (loopback health check on 127.0.0.1)"

HTW_PID=""
NGX_PID=""
SRV_PID=""
STOPPING=0

cleanup() {
    STOPPING=1
    kill "$HTW_PID" "$NGX_PID" "$SRV_PID" 2>/dev/null || true
    wait 2>/dev/null || true
    exit 0
}
trap cleanup TERM INT

attempt=1
while [ "$attempt" -le 3 ]; do
    rm -f "$DATA_DIR"/grpc-*.sock 2>/dev/null || true

    "$APP_ROOT/bin/htwicket" --config "$APP_ROOT/etc/htwicket.toml" serve >>"$APP_ROOT/logs/htwicket.log" 2>&1 &
    HTW_PID=$!

    for _ in $(seq 1 50); do
        if "$APP_ROOT/bin/htwicket" --config "$APP_ROOT/etc/htwicket.toml" healthz >/dev/null 2>&1; then
            break
        fi
        sleep 0.2
    done

    /usr/sbin/nginx -c "$NGINX_CONF" -g 'daemon off;' >>"$APP_ROOT/logs/nginx.log" 2>&1 &
    NGX_PID=$!

    bash "$APP_ROOT/bin/run-with-conf.sh" "$APP_ROOT/run/clapshot-server.conf" >>"$APP_ROOT/logs/server.log" 2>&1 &
    SRV_PID=$!
    attempt_start=$(date +%s)

    wait -n
    STATUS=$?
    [ "$STOPPING" = "1" ] && exit 0

    kill "$HTW_PID" "$NGX_PID" "$SRV_PID" 2>/dev/null || true
    wait 2>/dev/null || true
    elapsed=$(( $(date +%s) - attempt_start ))

    if [ "$elapsed" -ge 20 ]; then
        log "a child process exited after ${elapsed}s with status $STATUS, stopping the stack"
        exit "$STATUS"
    fi

    log "stack exited early after ${elapsed}s with status $STATUS, retrying (${attempt}/3)"
    attempt=$((attempt + 1))
    sleep 2
done

log "stack failed to stay running after 3 attempts"
exit 1
