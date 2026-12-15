#!/usr/bin/env bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
set -euo pipefail
systemctl start docker
echo
cat /proc/cpuinfo
echo
docker image rm -f almalinux:9 || true
sleep 5
docker image pull almalinux:9
if [ "$(cat /proc/cpuinfo | grep -i '^processor' | wc -l)" -gt 1 ]; then
    docker run --cpus="$(cat /proc/cpuinfo | grep -i '^processor' | wc -l).0" --rm --name al9 -itd almalinux:9 bash
else
    docker run --rm --name al9 -itd almalinux:9 bash
fi
sleep 5
docker exec al9 dnf clean all
docker exec al9 dnf makecache
docker exec al9 dnf install -y bash

docker exec al9 /bin/bash -c 'dnf makecache; dnf install -y dnf-plugins-core epel-release; dnf config-manager --set-enabled plus; dnf config-manager --set-enabled crb; /usr/bin/crb enable'
docker exec al9 /bin/bash -c 'dnf makecache; dnf upgrade -y dnf-plugins-core epel-release; dnf install -y almalinux-release-devel; dnf makecache; dnf upgrade -y; dnf repolist'
docker exec al9 /bin/bash -c 'dnf install -y wget ca-certificates bash'
docker exec al9 /bin/bash -c 'dnf install -y --allowerasing curl coreutils'
docker exec al9 /bin/bash -c 'dnf install -y binutils findutils util-linux diffutils sed gawk grep patch patchelf file which less tar gzip bzip2 xz bash-completion'
docker exec al9 /bin/bash -c 'dnf install -y glibc glibc-common glibc-devel glibc-headers glibc-static gcc cpp gcc-c++ libstdc++ libstdc++-devel libstdc++-static make m4 libtool pkgconf groff-base cmake ninja-build python3 python3-devel perl perl-devel git'
docker exec al9 /bin/bash -c 'dnf install -y bzip2-libs bzip2-devel bzip2-static xz-libs xz-devel xz-static lksctp-tools lksctp-tools-devel sqlite sqlite-devel sqlite-libs capnproto capnproto-devel capnproto-libs openssl openssl-libs openssl-devel glib2-devel'
docker exec al9 /bin/bash -c 'dnf install -y llvm llvm-devel llvm-libs llvm-static clang clang-devel clang-libs gcc-toolset-15-gcc gcc-toolset-15-gcc-c++ gcc-toolset-15-libstdc++-devel gcc-toolset-15-binutils gcc-toolset-15-runtime'

docker exec al9 /bin/bash -c 'ln -svf bash /bin/sh'
docker exec al9 /bin/bash -c 'rm -fr /tmp/*'
docker exec al9 bash -c "echo 'alias ll='\''/bin/ls --color -lah'\''' >> /etc/bashrc"

docker cp build-on-al9.sh al9:/home/build-on-al9.sh
docker exec al9 /bin/bash /home/build-on-al9.sh

docker cp al9:/tmp/_out /tmp/
exit
