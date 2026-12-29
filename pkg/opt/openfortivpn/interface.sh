#!/bin/bash
# Commit handler for "interfaces openfortivpn <fortvpnN>" (called by the EdgeOS config system).
ACTION=$1
IF=$2
API=${vyatta_sbindir:-/opt/vyatta/sbin}/my_cli_shell_api
DIR=/config/openfortivpn
CONF=$DIR/$IF.conf
PID=/var/run/openfortivpn-$IF.pid
RUNNER=/opt/openfortivpn/runner.sh

val() { $API returnValue interfaces openfortivpn "$IF" "$@"; }
vals() { $API returnValues interfaces openfortivpn "$IF" "$@"; }
exists() { $API exists interfaces openfortivpn "$IF" "$@"; }

stop() {
    if [ -f "$PID" ]; then
        local p
        p=$(cat "$PID")
        # The runner is a session leader: stop it with openfortivpn and pppd
        sudo kill -TERM -- "-$p" 2>/dev/null || sudo kill -TERM "$p" 2>/dev/null
        for _ in 1 2 3 4 5 6 7 8 9 10; do
            sudo kill -0 "$p" 2>/dev/null || break
            sleep 0.5
        done
        sudo kill -KILL -- "-$p" 2>/dev/null
        sudo rm -f "$PID"
    fi
}

start() {
    sudo mkdir -p "$DIR"
    sudo chmod 700 "$DIR"
    local tmp
    tmp=$(mktemp)
    {
        echo "host = $(val server)"
        echo "port = $(val port)"
        echo "username = $(val username)"
        echo "password = $(val password)"
        exists realm && echo "realm = $(val realm)"
        local c
        for c in $(vals trusted-cert); do echo "trusted-cert = ${c,,}"; done
        echo "set-routes = 0"
        echo "set-dns = 0"
        echo "pppd-use-peerdns = 0"
        echo "pppd-ifname = $IF"
        # Remote address 169.254.2.1: the gateway's public IP as ppp peer would route the
        # VPN's own TLS connection into the tunnel (loop, link drops after ~40 s)
        echo "pppd-accept-remote = 0"
    } > "$tmp"
    sudo install -m 600 -o root -g root "$tmp" "$CONF"
    rm -f "$tmp"
    sudo /sbin/start-stop-daemon -S -b -m -p "$PID" -x "$RUNNER" -- "$IF"
}

case "$ACTION" in
    DELETE)
        stop
        sudo rm -f "$CONF" "$DIR/$IF.cert"
        ;;
    *)
        stop
        if exists disable; then
            echo "$IF: disabled"
        else
            start
        fi
        ;;
esac
exit 0
