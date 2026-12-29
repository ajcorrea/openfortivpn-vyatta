#!/bin/sh
# Builds a fully static openfortivpn for EdgeRouter (MIPS32 big-endian, musl, OpenSSL 3 built in).
# The binary does not depend on the EdgeOS libraries (works on EdgeOS 2.x/3.x and 4.x).
# Requirements: python3 + pip (zig), curl, autoconf, automake, pkg-config, binutils-mips-linux-gnu (strip).
set -eu
OFV_VERSION="${OFV_VERSION:-1.23.1}"
OSSL_VERSION="${OSSL_VERSION:-3.0.15}"
WORK="${WORK:-$(pwd)/work}"
OUT="${OUT:-$(pwd)/out}"
mkdir -p "$WORK/tc" "$WORK/src" "$OUT"

pip install --break-system-packages -q ziglang
ZIG=$(python3 -c "import ziglang,os;print(os.path.join(os.path.dirname(ziglang.__file__),'zig'))")
printf '#!/bin/sh\nexec %s cc -target mips-linux-musleabi -mcpu=mips32r2 -Os "$@"\n' "$ZIG" > "$WORK/tc/cc"
printf '#!/bin/sh\nexec %s ar "$@"\n' "$ZIG" > "$WORK/tc/ar"
printf '#!/bin/sh\nexec %s ranlib "$@"\n' "$ZIG" > "$WORK/tc/ranlib"
chmod +x "$WORK/tc/"*

cd "$WORK/src"
[ -f ossl.tar.gz ] || curl -fsSL -o ossl.tar.gz "https://github.com/openssl/openssl/releases/download/openssl-$OSSL_VERSION/openssl-$OSSL_VERSION.tar.gz"
[ -f ofv.tar.gz ] || curl -fsSL -o ofv.tar.gz "https://github.com/adrienverge/openfortivpn/archive/refs/tags/v$OFV_VERSION.tar.gz"
rm -rf "openssl-$OSSL_VERSION" "openfortivpn-$OFV_VERSION" "$WORK/sysroot"
tar xzf ossl.tar.gz && tar xzf ofv.tar.gz

# OpenSSL: static, no asm (lld + MIPS asm relocations), no clang atomics (no libatomic on musl/mips32)
cd "$WORK/src/openssl-$OSSL_VERSION"
CC="$WORK/tc/cc" AR="$WORK/tc/ar" RANLIB="$WORK/tc/ranlib" ./Configure linux-mips32 \
  no-asm no-shared no-tests no-engine no-dso no-async no-afalgeng no-comp no-legacy -DBROKEN_CLANG_ATOMICS \
  --prefix="$WORK/sysroot" --libdir=lib --openssldir=/etc/ssl
make -j"$(nproc)" build_libs
make install_dev

# openfortivpn: static; routes and DNS are handled by EdgeOS (interface-route), pppd is the EdgeOS one
cd "$WORK/src/openfortivpn-$OFV_VERSION"
./autogen.sh
PKG_CONFIG_PATH="$WORK/sysroot/lib/pkgconfig" PKG_CONFIG_LIBDIR="$WORK/sysroot/lib/pkgconfig" \
CC="$WORK/tc/cc" AR="$WORK/tc/ar" RANLIB="$WORK/tc/ranlib" LDFLAGS="-static" \
  ./configure --host=mips-linux-musl --prefix=/opt/openfortivpn --sysconfdir=/config \
  --with-pppd=/usr/sbin/pppd --enable-proc --with-rt_dst=yes --with-resolvconf=DISABLED
make -j"$(nproc)"
mips-linux-gnu-strip -o "$OUT/openfortivpn" openfortivpn
file "$OUT/openfortivpn"
