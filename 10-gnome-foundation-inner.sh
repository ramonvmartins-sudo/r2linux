#!/bin/bash
set -e
cd /sources

echo "===PKG: wayland (rebuild com libdir correto)==="
rm -rf wayland-1.23.0
tar -xf wayland-1.23.0.tar.xz
cd wayland-1.23.0
mkdir build && cd build
meson setup .. --prefix=/usr --libdir=/usr/lib --buildtype=release -D documentation=false
ninja
ninja install
cd /sources
rm -rf wayland-1.23.0

echo "===PKG: wayland-protocols (ja instalado, pulando)==="
echo "===PKG: libdrm (ja instalado, pulando)==="

echo "===PKG: mesa==="
rm -rf mesa-24.1.5
tar -xf mesa-24.1.5.tar.xz
cd mesa-24.1.5
mkdir build && cd build
meson setup .. --prefix=/usr --libdir=/usr/lib --buildtype=release \
      -D platforms=wayland     \
      -D gallium-drivers=swrast \
      -D glx=disabled          \
      -D vulkan-drivers=''     \
      -D valgrind=disabled     \
      -D libunwind=disabled
ninja
ninja install
cd /sources
rm -rf mesa-24.1.5

echo "===FUNDACAO GRAFICA WAYLAND INSTALADA==="
