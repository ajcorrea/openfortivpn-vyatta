# openfortivpn-vyatta

Fortinet SSL VPN client ([openfortivpn](https://github.com/adrienverge/openfortivpn)) for Ubiquiti EdgeRouter (EdgeOS), configured with `configure` commands like the WireGuard package.

**Status:** beta — being tested on EdgeRouter Lite 3-Port, EdgeOS 3.0.1.

## What it does

- `openfortivpn` 1.23.1, fully static (OpenSSL included): it does not depend on the EdgeOS libraries.
- `interfaces openfortivpn fortvpnN` configuration nodes. The tunnel is a normal ppp interface named `fortvpnN`.
- Routes are yours: use `protocols static interface-route ... next-hop-interface fortvpnN` (the gateway's split-tunnel routes and DNS are ignored).
- Gateway certificate: learned on the first connection and saved in `/config/openfortivpn/fortvpnN.cert` (trust on first use, like SSH). A different certificate later is refused. You can also set `trusted-cert` yourself.
- Reconnects by itself. After an authentication failure it waits 5 minutes, so the gateway does not lock the account.

## Install

On the router:

```
curl -fL -o /tmp/openfortivpn-vyatta_0.1.0_mips.deb https://raw.githubusercontent.com/ajcorrea/openfortivpn-vyatta/main/dist/openfortivpn-vyatta_0.1.0_mips.deb
sudo dpkg -i /tmp/openfortivpn-vyatta_0.1.0_mips.deb
```

Or copy the `.deb` yourself and:

```
sudo dpkg -i openfortivpn-vyatta_0.1.0_mips.deb
```

To keep it after a firmware upgrade:

```
sudo mkdir -p /config/data/firstboot/install-packages
sudo cp openfortivpn-vyatta_0.1.0_mips.deb /config/data/firstboot/install-packages/
```

## Configure

```
configure
set interfaces openfortivpn fortvpn0 server 203.0.113.10
set interfaces openfortivpn fortvpn0 port 443
set interfaces openfortivpn fortvpn0 username myuser
set interfaces openfortivpn fortvpn0 password 'mypassword'
set interfaces openfortivpn fortvpn0 description 'Datacenter'

# what goes through the tunnel
set protocols static interface-route 10.20.30.40/32 next-hop-interface fortvpn0

# LAN hosts behind the router: hide them behind the tunnel address
set service nat rule 5100 description 'LAN -> fortvpn0'
set service nat rule 5100 outbound-interface fortvpn0
set service nat rule 5100 type masquerade
commit ; save
```

Other options: `realm`, `trusted-cert <sha256>` (repeatable), `disable`.

## Status

```
show interfaces openfortivpn
show interfaces openfortivpn fortvpn0
show interfaces openfortivpn fortvpn0 log
```

Files: `/config/openfortivpn/` (config generated at commit, learned certificate), `/var/log/openfortivpn-fortvpnN.log`.

## Build

`build/build.sh` (static openfortivpn, MIPS32 big-endian, with zig + musl) then `build/package.sh` (the `.deb`).

License: GPL-3.0 (same as openfortivpn).
