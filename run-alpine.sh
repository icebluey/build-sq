#!/usr/bin/env bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
set -euo pipefail
systemctl start docker
sleep 5
echo
cat /proc/cpuinfo
echo
docker image rm -f alpine:3.25 || true
sleep 5
docker image pull alpine:3.25
if [ "$(cat /proc/cpuinfo | grep -i '^processor' | wc -l)" -gt 1 ]; then
    docker run --cpus="$(cat /proc/cpuinfo | grep -i '^processor' | wc -l).0" --rm --name alpi -itd alpine:3.25
else
    docker run --rm --name alpi -itd alpine:3.25
fi
sleep 5
docker exec alpi apk update
docker exec alpi apk upgrade --no-cache

docker exec alpi apk add --no-cache wget ca-certificates bash
docker exec alpi apk add --no-cache binutils coreutils findutils util-linux util-linux-misc sed gawk grep patch patchelf file tar gzip bzip2 bzip2-dev bzip2-static libbz2 xz xz-dev xz-libs xz-static perl perl-dev curl liblksctp lksctp-tools lksctp-tools-dev lksctp-tools-static
docker exec alpi apk add --no-cache build-base libgcc-static musl-dev linux-headers gcompat cmake ninja-build git pkgconf python3 python3-dev openssl openssl-dev openssl-libs-static sqlite sqlite-dev sqlite-libs sqlite-static capnproto capnproto-dev

#docker exec alpi apk add --no-cache llvm23 llvm23-dev llvm23-libs llvm23-static clang23 clang23-dev clang23-libs clang23-static clang23-libclang

docker exec alpi apk add --no-cache rust cargo rustfmt rust-clippy
_llvm_major_ver=$(docker exec alpi /usr/bin/rustc -vV | grep -i '^LLVM ' | cut -d. -f1 | awk '{print $NF}')
docker exec alpi apk add --no-cache llvm${_llvm_major_ver} llvm${_llvm_major_ver}-dev llvm${_llvm_major_ver}-libs llvm${_llvm_major_ver}-static clang${_llvm_major_ver} clang${_llvm_major_ver}-dev clang${_llvm_major_ver}-libs clang${_llvm_major_ver}-static clang${_llvm_major_ver}-libclang

docker exec alpi /bin/ln -svf bash /bin/sh
docker exec alpi /bin/bash -c '/bin/rm -fr /tmp/*'
docker cp build-on-alpine.sh alpi:/home/build-on-alpine.sh
docker exec alpi /bin/bash /home/build-on-alpine.sh

docker cp alpi:/tmp/_out /tmp/
exit
