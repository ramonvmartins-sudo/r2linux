#!/bin/bash
set -e
cd /sources

echo "===PKG: libSM (ja instalado, pulando)==="

echo "===PKG: libwacom (ja instalado, pulando)==="

echo "===PKG: xcb-util (ja instalado, pulando)==="
echo "===PKG: startup-notification (ja instalado, pulando)==="

echo "===PKG: mutter (build completo)==="
rm -rf mutter-46.4
tar -xf mutter-46.4.tar.xz
cd mutter-46.4
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D tests=false \
            -D profiler=false \
            -D sound_player=false \
            -D xwayland=false \
            ..
ninja
ninja install
cd /sources
rm -rf mutter-46.4

echo "===MUTTER INSTALADO==="
