#!/bin/bash
# Keeps one openfortivpn tunnel up. Learns the gateway certificate on the first connection
# (trust on first use, like SSH) and refuses a different certificate afterwards.
IF=$1
DIR=/config/openfortivpn
CONF=$DIR/$IF.conf
CERT=$DIR/$IF.cert
LOG=/var/log/openfortivpn-$IF.log
BIN=/opt/openfortivpn/bin/openfortivpn

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') [runner] $*" >> "$LOG"; }

child=0
trap 'log "stopping"; [ $child -gt 0 ] && kill -TERM $child 2>/dev/null; wait $child 2>/dev/null; exit 0' TERM INT

# Keep the log small (RAM disk)
trim() { [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 524288 ] && tail -n 2000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"; }

# Some gateways force their public IP as the ppp peer address. The kernel then adds a
# /32 route to the gateway through the tunnel, the VPN's own TLS connection goes into
# the tunnel and the link dies (~40 s, "received 0 bytes"). Remove that route: the
# gateway stays reachable through the normal default route.
watch_peer() {
    local pid=$1 peer done=""
    while kill -0 "$pid" 2>/dev/null; do
        peer=$(ip -4 -o addr show dev "$IF" 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="peer"){split($(i+1),a,"/"); print a[1]}}')
        if [ -n "$peer" ]; then
            # main table and any other table (EdgeOS load-balance copies the
            # interface routes into its own tables, e.g. 201/202 used by lb-local)
            local t
            for t in $(ip -4 route show table all exact "$peer/32" dev "$IF" 2>/dev/null \
                       | awk '{t="main"; for(i=1;i<=NF;i++) if($i=="table") t=$(i+1); print t}' | sort -u); do
                [ "$t" = "local" ] && continue
                if ip -4 route del "$peer/32" dev "$IF" table "$t" 2>/dev/null; then
                    case " $done " in
                        *" $peer|$t "*) ;;
                        *) log "removed route to the gateway peer $peer through $IF (table $t)"; done="$done $peer|$t" ;;
                    esac
                fi
            done
        fi
        sleep 1
    done
}

log "starting $IF"
# Config files written by 0.1.0 lack this line (see interface.sh)
grep -q '^pppd-accept-remote' "$CONF" || echo "pppd-accept-remote = 0" >> "$CONF"
delay=5
while true; do
    trim
    # One connection per run: reconnects are done by this loop (with back-off)
    args=(-c "$CONF")
    if ! grep -q '^trusted-cert' "$CONF" && [ -s "$CERT" ]; then
        args+=(--trusted-cert "$(cat "$CERT")")
    fi
    start=$(date +%s)
    "$BIN" "${args[@]}" >> "$LOG" 2>&1 &
    child=$!
    watch_peer $child &
    watcher=$!
    wait $child
    rc=$?
    kill $watcher 2>/dev/null
    child=0
    # First connection: save the certificate digest shown by openfortivpn and retry at once
    if ! grep -q '^trusted-cert' "$CONF" && [ ! -s "$CERT" ]; then
        d=$(tail -n 80 "$LOG" | grep -o -- '--trusted-cert [0-9a-f]\{64\}' | tail -n 1 | awk '{print $2}')
        if [ -n "$d" ]; then
            echo "$d" > "$CERT"
            chmod 600 "$CERT"
            log "gateway certificate learned: $d (saved in $CERT)"
            continue
        fi
    fi
    last=$(tail -n 20 "$LOG")
    if echo "$last" | grep -q 'not in the local whitelist'; then
        log "ERROR: the gateway certificate changed and is not trusted. If the change is expected, delete $CERT (or set trusted-cert) and commit again."
        delay=60
    elif echo "$last" | grep -q 'Could not authenticate'; then
        # Wrong user/password: wait longer so the gateway does not lock the account
        log "ERROR: authentication failed: check username/password (next try in 5 min)"
        delay=300
    elif [ $(( $(date +%s) - start )) -lt 30 ]; then
        # Failed right away (gateway down, no internet): back-off up to 60 s
        delay=$(( delay < 60 ? delay * 2 : 60 ))
    else
        delay=5
    fi
    log "openfortivpn exited (code $rc); retrying in ${delay}s"
    sleep $delay &
    child=$!
    wait $child
    child=0
done
