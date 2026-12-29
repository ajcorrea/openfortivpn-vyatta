# openfortivpn-vyatta

Fortinet SSL VPN client ([openfortivpn](https://github.com/adrienverge/openfortivpn)) for Ubiquiti EdgeRouter (EdgeOS), with `configure` commands in the same style as the WireGuard package.

**Status:** work in progress.

- `build/build.sh` — builds a fully static `openfortivpn` for EdgeRouter (MIPS32 big-endian, OpenSSL built in). It does not depend on the EdgeOS libraries.

Tested target: EdgeRouter Lite 3-Port, EdgeOS 3.0.1 (Debian 9, pppd 2.4.7).

License: GPL-3.0 (same as openfortivpn).
