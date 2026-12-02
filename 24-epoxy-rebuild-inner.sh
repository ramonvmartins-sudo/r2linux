#!/bin/bash
set -e
cd /sources

echo "===PKG: libepoxy (rebuild, agora com glx disponivel)==="
rm -rf libepoxy-1.5.10
tar -xf libepoxy-1.5.10.tar.xz
cd libepoxy-1.5.10
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf libepoxy-1.5.10

echo "===LIBEPOXY RECONSTRUIDO==="
