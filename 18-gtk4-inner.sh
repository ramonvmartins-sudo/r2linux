#!/bin/bash
set -e
cd /sources

echo "===PKG: pygobject3 (ja instalado, pulando)==="

echo "===PKG: libtiff (ja instalado, pulando)==="

echo "===PKG: graphene (rebuild com introspection, faltava Graphene-1.0.gir)==="
rm -rf graphene-1.10.8
tar -xf graphene-1.10.8.tar.xz
cd graphene-1.10.8
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D introspection=enabled ..
ninja
ninja install
cd /sources
rm -rf graphene-1.10.8

echo "===PKG: gtk4==="
rm -rf gtk-4.14.5
tar -xf gtk-4.14.5.tar.xz
cd gtk-4.14.5
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D broadway-backend=true \
            -D introspection=enabled \
            -D vulkan=disabled       \
            -D x11-backend=false     \
            -D wayland-backend=true  \
            -D media-gstreamer=disabled \
            ..
ninja
ninja install
cd /sources
rm -rf gtk-4.14.5

echo "===PKG: mutter (meson setup only, para descobrir proximo bloqueio)==="
rm -rf mutter-46.4
tar -xf mutter-46.4.tar.xz
cd mutter-46.4
mkdir build && cd build
set +e
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D tests=false -D profiler=false .. 2>&1 | tee /tmp/mutter-meson.log
MESON_RC=$?
set -e
echo "MESON_SETUP_RC=${MESON_RC}"

echo "===PYGOBJECT+GTK4 INSTALADOS, MUTTER MESON TESTADO==="
