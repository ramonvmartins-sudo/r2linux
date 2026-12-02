#!/bin/bash
set -e
cd /sources

echo "===PKG: libsndfile==="
rm -rf libsndfile-1.2.2
tar -xf libsndfile-1.2.2.tar.xz
cd libsndfile-1.2.2
./configure --prefix=/usr --libdir=/usr/lib --docdir=/usr/share/doc/libsndfile-1.2.2
make
make install
cd /sources
rm -rf libsndfile-1.2.2

echo "===PKG: pulseaudio (somente libpulse, daemon=false pois usamos pipewire-pulse)==="
rm -rf pulseaudio-17.0
tar -xf pulseaudio-17.0.tar.xz
cd pulseaudio-17.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D daemon=false     \
            -D doxygen=false    \
            -D bluez5=disabled  \
            -D tests=false      \
            ..
ninja
ninja install
cd /sources
rm -rf pulseaudio-17.0

echo "===LIBPULSE INSTALADO==="
