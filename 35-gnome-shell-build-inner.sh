#!/bin/bash
set -e
cd /sources

echo "===PKG: gnome-shell (build completo)==="
rm -rf gnome-shell-46.4
tar -xf gnome-shell-46.4.tar.xz
cd gnome-shell-46.4
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D systemd=true \
            -D tests=false  \
            ..
ninja
ninja install
cd /sources
rm -rf gnome-shell-46.4

echo "===GNOME-SHELL INSTALADO==="
