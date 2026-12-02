#!/bin/bash
set -e
cd /sources

echo "===PKG: cairo (rebuild, agora com x11/xlib disponivel)==="
rm -rf cairo-1.18.0
tar -xf cairo-1.18.0.tar.xz
cd cairo-1.18.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf cairo-1.18.0

echo "===CAIRO RECONSTRUIDO==="
