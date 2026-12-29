#!/bin/bash
# "show interfaces openfortivpn [<if> [log]]"
DIR=/config/openfortivpn
one() {
    local IF=$1 st="down" addr peer
    local p=/var/run/openfortivpn-$IF.pid
    if [ -f "$p" ] && kill -0 "$(cat "$p")" 2>/dev/null; then st="connecting"; else st="stopped"; fi
    if ip link show "$IF" >/dev/null 2>&1; then
        st="up"
        addr=$(ip -4 -o addr show dev "$IF" | awk '{print $4}')
        peer=$(ip -4 -o addr show dev "$IF" | awk '{for(i=1;i<=NF;i++) if($i=="peer") print $(i+1)}')
    fi
    local srv
    srv=$(sudo awk -F' = ' '$1=="host"{h=$2} $1=="port"{p=$2} END{print h":"p}' "$DIR/$IF.conf" 2>/dev/null)
    printf "%-10s %-11s %-22s %-18s %s\n" "$IF" "$st" "${srv:--}" "${addr:--}" "${peer:--}"
}
ifs() { sudo ls "$DIR" 2>/dev/null | sed -n 's/\.conf$//p'; }
if [ "$2" = "log" ] && [ -n "$1" ]; then
    sudo tail -n "${3:-40}" "/var/log/openfortivpn-$1.log" 2>/dev/null
    exit 0
fi
printf "%-10s %-11s %-22s %-18s %s\n" "Interface" "State" "Gateway" "Address" "Peer"
if [ -n "$1" ]; then
    one "$1"
    c=$(sudo cat "$DIR/$1.cert" 2>/dev/null)
    [ -n "$c" ] && echo "Learned certificate: $c"
else
    for i in $(ifs); do one "$i"; done
fi
