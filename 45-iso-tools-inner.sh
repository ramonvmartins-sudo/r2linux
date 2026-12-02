#!/bin/bash
set -e
cd /sources

echo "===PKG: squashfs-tools==="
rm -rf squashfs-tools-4.7.5
curl -sL -o squashfs-tools-4.7.5.tar.gz \
  https://github.com/plougher/squashfs-tools/archive/refs/tags/4.7.5.tar.gz
tar -xf squashfs-tools-4.7.5.tar.gz
cd squashfs-tools-4.7.5/squashfs-tools
make -j$(nproc) GZIP_SUPPORT=1 XZ_SUPPORT=1 LZ4_SUPPORT=1 LZO_SUPPORT=0 ZSTD_SUPPORT=1 \
     INSTALL_PREFIX=/usr
make install INSTALL_PREFIX=/usr
cd /sources
rm -rf squashfs-tools-4.7.5 squashfs-tools-4.7.5.tar.gz

echo "===PKG: xorriso==="
rm -rf xorriso-1.5.9
curl -sO https://ftp.gnu.org/gnu/xorriso/xorriso-1.5.9.tar.gz
tar -xf xorriso-1.5.9.tar.gz
cd xorriso-1.5.9
./configure --prefix=/usr
make -j$(nproc)
make install
cd /sources
rm -rf xorriso-1.5.9 xorriso-1.5.9.tar.gz

echo "===FERRAMENTAS DE ISO INSTALADAS==="
mksquashfs -version | head -1
xorriso -version | head -1
