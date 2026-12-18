#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022

set -euo pipefail

. /opt/rh/gcc-toolset-15/enable

_install_rust() {
    set -euo pipefail
    cd /tmp
    _stable_ver="$(wget -qO- 'https://forge.rust-lang.org/infra/other-installation-methods.html' | grep -i x86_64-unknown-linux-gnu | sed 's|"|\n|g' | grep -ivE 'alpha|beta|night' | grep -i "https://.*x86_64-unknown-linux-gnu" | sed 's|.*rust-||g; s|-x86.*||g' | sort -V | tail -n 1)"
    curl --proto '=https' --tlsv1.3 -sSf https://sh.rustup.rs -o .install_rust.sh
    rm -fr ~/.rustup
    rm -fr /usr/local/rust
    mkdir /usr/local/rust
    export CARGO_HOME=/usr/local/rust
    export RUSTUP_HOME=/usr/local/rust

    case "$(ldd --version 2>&1)" in
        *musl*) _libc=musl;;
        *"GNU libc"*|*"GLIBC"*) _libc=gnu;;
        *) echo "Unknown libc" >&2; exit 1;;
    esac
    case "$(uname -m)" in
        x86_64) _arch=x86_64;;
        *) echo "Unsupported architecture: $(uname -m)" >&2; exit 1;;
    esac
    _default_host="${_arch}-unknown-linux-${_libc}"

    bash .install_rust.sh -v --default-host ${_default_host} --default-toolchain ${_stable_ver} --profile default -y
    #sed "/export PATH=/a\        export CARGO_HOME='.cargo'" -i /usr/local/rust/env
    #sed "/export PATH=/a\        export RUSTUP_HOME='/usr/local/rust'" -i /usr/local/rust/env
    perl -i -pe 's/^([ \t]*)export PATH=.*/$&\n${1}export RUSTUP_HOME='\''\/usr\/local\/rust'\''\n${1}export CARGO_HOME='\''.cargo'\''/' /usr/local/rust/env
    cat /usr/local/rust/env
    . /usr/local/rust/env
    cargo --version
    rm -f .install_rust.sh
}

_build_zlib() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _zlib_ver="$(wget -qO- 'https://github.com/madler/zlib/releases' | grep -i 'zlib/releases/tag/v' | sed 's|"|\n|g' | grep -i 'zlib/releases/tag/v' | sed 's|.*[Vv]||g' | sort -V | tail -n 1)"
    wget -c -t 9 -T 9 "https://github.com/madler/zlib/releases/download/v${_zlib_ver}/zlib-${_zlib_ver}.tar.gz"
    tar -xof zlib-*.tar.*
    sleep 1
    rm -f zlib-*.tar*
    cd zlib-*
    ./configure --prefix=/usr --libdir=/usr/lib64 --includedir=/usr/include --64
    make -j$(nproc --all) all
    rm -fr /tmp/zlib
    make DESTDIR=/tmp/zlib install
    cd /tmp/zlib
    find usr/lib64/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
	/bin/rm -f /usr/lib64/libz.so
    /bin/rm -f /usr/lib64/libz.so*
    /bin/rm -f /usr/lib64/libz.a
	/bin/rm -f /usr/include/zconf.h /usr/include/zlib.h
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/zlib
    /sbin/ldconfig
	export _zlib_ver
}
_build_zlib

_build_sqlite() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _sqlite_path="$(wget -qO- 'https://www.sqlite.org/download.html' | grep -i '20[2-9][4-9]/sqlite-autoconf-[1-9]' | sed 's|,|\n|g' | grep -i '^20[2-9][4-9]/sqlite-autoconf-[1-9]')"
    wget -c -t 9 -T 9 "https://www.sqlite.org/${_sqlite_path}"
    tar -xof sqlite-*.tar*
    sleep 1
    rm -f sqlite-*.tar*
    cd sqlite-*
    sed 's|http://|https://|g' -i configure shell.c sqlite3.1 sqlite3.c sqlite3.h sqlite3.rc
    sed 's|^LDFLAGS.rpath = .*|LDFLAGS.rpath =|g' -i Makefile.in
    ./configure \
    --enable-shared --enable-static \
    --all --enable-math --enable-json --enable-load-extension \
    --prefix=/usr --libdir=/usr/lib64 --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/sqlite
    make install DESTDIR=/tmp/sqlite
    cd /tmp/sqlite
    find usr/lib64/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    find usr/bin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    rm -f /usr/lib64/libsqlite3.*
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/sqlite
    /sbin/ldconfig
	_sqlite_ver="$(echo ${_sqlite_path} | sed -E 's|.*sqlite-autoconf-([0-9])([0-9]{2})([0-9]{2})00.*|\1.\2.\3|' | sed -E 's/\.0*([0-9]+)$/.\1/')"
	export _sqlite_ver
}
_build_sqlite

_build_openssl41() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _openssl41_ver="$(wget -qO- 'https://openssl-library.org/source/index.html' | grep 'openssl-4\.1\.' | sed 's|"|\n|g' | sed 's|/|\n|g' | grep -i '^openssl-4\.1\..*\.tar\.gz$' | cut -d- -f2 | sed 's|\.tar.*||g' | sort -V | uniq | tail -n 1)"
    wget -c -t 9 -T 9 https://github.com/openssl/openssl/releases/download/openssl-${_openssl41_ver}/openssl-${_openssl41_ver}.tar.gz
    tar -xof openssl-*.tar*
    rm -f openssl-*.tar*
    cd openssl-*
    sed '/install_docs:/s| install_html_docs||g' -i Configurations/unix-Makefile.tmpl
    HASHBANGPERL=/usr/bin/perl
    ./Configure \
    --prefix=/usr \
    --libdir=/usr/lib64 \
    --openssldir=/etc/pki/tls \
    enable-zlib no-zstd no-brotli \
    enable-argon2 enable-tls1_3 threads \
    enable-camellia enable-seed \
    enable-rfc3779 enable-sctp enable-cms \
    enable-dsa enable-ec enable-ech enable-ecx \
    enable-ec_nistp_64_gcc_128 \
    enable-poly1305 enable-quic \
    enable-ml-kem enable-ml-dsa enable-slh-dsa \
    enable-md2 enable-rc5 \
    no-mdc2 no-ec2m no-ktls \
    no-sm2 no-sm2-precomp no-sm3 no-sm4 \
    no-module no-dso \
    shared linux-x86_64 '-DDEVRANDOM="\"/dev/urandom\""'
    perl configdata.pm --dump
    make -j$(nproc --all) all
    rm -fr /tmp/openssl41
    make DESTDIR=/tmp/openssl41 install_sw
    cd /tmp/openssl41
    sed 's|http://|https://|g' -i usr/lib64/pkgconfig/*.pc
    find usr/lib64/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    find usr/bin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    /bin/rm -fr /usr/include/openssl /usr/include/x86_64-linux-gnu/openssl
    /bin/rm -f /usr/lib64/libcrypto.a
    /bin/rm -f /usr/lib64/libssl.a
    /bin/rm -f /usr/lib64/libcrypto.so
    /bin/rm -f /usr/lib64/libssl.so
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/openssl41
    /sbin/ldconfig
	export _openssl41_ver
}
_build_openssl41

_install_rust
. /usr/local/rust/env

mkdir -p /usr/src && cd /usr/src
rm -fr sequoia-sq
git clone https://gitlab.com/sequoia-pgp/sequoia-sq.git
cd sequoia-sq
git tag | sort -V
_tag_name="$(git tag | grep -iEv 'alpha|beta|rc' | grep -iEv '^v0|v1\.[0-4]|^sqz' | sort -V | tail -n 1)"
git checkout "${_tag_name}"
sleep 1
rm -fr .git

rm -f /usr/local/bin/cc-static.sh
cat > /usr/local/bin/cc-static.sh <<'EOF'
#!/bin/sh
output=
expect_output=0
for arg in "$@"; do
    if [ "$expect_output" -eq 1 ]; then
        output=$arg
        expect_output=0
        continue
    fi
    if [ "$arg" = "-o" ]; then
        expect_output=1
    fi
done
case "$output" in
    */release/build/sequoia-sq/*/out/sq)
        #exec cc -Wl,-Bstatic -static -no-pie "$@" -Wl,-Bstatic -static -no-pie -lz
		exec cc -Wl,-Bstatic -static-pie "$@" -Wl,-Bstatic -static-pie -lz
		;;
    *)
        exec cc "$@"
        ;;
esac
EOF

chmod 0755 /usr/local/bin/cc-static.sh
cat /usr/local/bin/cc-static.sh

rm -fr .cargo && mkdir .cargo
cat > .cargo/config.toml <<'EOF'
[build]
target = "x86_64-unknown-linux-gnu"

[target.x86_64-unknown-linux-gnu]
linker = "/usr/local/bin/cc-static.sh"
rustflags = [
    "-C", "target-feature=+crt-static",
    "-C", "relocation-model=pie",
    "-C", "debuginfo=0",
    "-C", "strip=symbols"
]
EOF

echo # .cargo/config.toml
cat .cargo/config.toml

cc -v
rustc -vV
cargo -vV

rm -fr /root/.cargo && rm -fr ~/.cargo

cargo tree --no-default-features --features crypto-openssl
cargo tree --no-default-features --features crypto-openssl -i reqwest

# Fix: `sq network search` segfaults in the static glibc build.
#
# By default reqwest resolves hostnames with getaddrinfo() on a thread pool.
# In a statically linked glibc binary, getaddrinfo() dlopen()s the host's NSS
# modules listed in /etc/nsswitch.conf (e.g. libnss_myhostname.so.2). Those
# modules need the host's dynamic libc.so.6, so two libcs end up in one
# process and it crashes with SIGSEGV.
#
# reqwest's "hickory-dns" feature replaces getaddrinfo() with a pure-Rust
# resolver (reads /etc/hosts and /etc/resolv.conf, no NSS, no dlopen).
# reqwest is only a transitive dependency (sequoia-net -> reqwest), so add a
# direct dependency on the very same version solely to turn that feature on
# through Cargo feature unification.
#
# The version must match the one sequoia-net already uses, otherwise a second,
# incompatible reqwest is built and the feature never reaches sequoia-net.
# Abort unless reqwest resolves to exactly one version.
_reqwest_ver="$(cargo tree --no-default-features --features crypto-openssl -e normal -i reqwest 2>&1 | sed -nE 's/^reqwest [Vv]([0-9][0-9A-Za-z.+-]*).*/\1/p' | sort -V | uniq)"
[[ -n "${_reqwest_ver}" && "${_reqwest_ver}" != *$'\n'* ]] || { echo "unexpected reqwest resolution" >&2; exit 1; }
cargo add -p sequoia-sq "reqwest@${_reqwest_ver}" --no-default-features --features hickory-dns

# Sanity check: fails (and aborts under set -e) if hickory-resolver did not
# end up in the dependency tree, i.e. the feature was not applied.
cargo tree --no-default-features --features crypto-openssl -e normal -i hickory-resolver

cargo build -vv --release -j$(( $(nproc) > 1 ? $(nproc) - 1 : 1 )) --target x86_64-unknown-linux-gnu --no-default-features --features crypto-openssl
sleep 1
rm -f /usr/local/bin/cc-static.sh
file target/x86_64-unknown-linux-gnu/release/sq
rm -fr /tmp/_out && mkdir /tmp/_out
cp -vf target/x86_64-unknown-linux-gnu/release/sq /tmp/_out/

install -m 0755 target/x86_64-unknown-linux-gnu/release/sq /usr/bin/
install -m 0755 target/x86_64-unknown-linux-gnu/release/sq /usr/local/bin/
/bin/rm -fr ~/.local/share/pgp.cert.d ~/.local/share/sequoia
sq version
sq key list >/dev/null 2>&1 || { echo '`sq key list` failed'; exit 1; }
sq network search alice@example.org >/dev/null 2>&1 || { echo '`sq network search alice@example.org` failed'; exit 1; }

cd /tmp/_out
chmod 0755 sq
./sq version 2>&1 | grep -i '^sq' | awk '{print $2}' > version.txt
_sq_ver="$(cat version.txt)"
sleep 2
tar -zcf sq-${_sq_ver}-glibc.tar.gz sq
sleep 2
sha256sum -b sq-${_sq_ver}-glibc.tar.gz > sq-${_sq_ver}-glibc.tar.gz.sha256
rm -f sq

cat > Changelog.md <<EOF
## Sequoia-PGP sq ${_sq_ver}

- Statically linked zlib v${_zlib_ver}
- Statically linked SQLite v${_sqlite_ver}
- Statically linked OpenSSL v${_openssl41_ver}
EOF

cat Changelog.md

echo
echo ' done'
echo
exit
