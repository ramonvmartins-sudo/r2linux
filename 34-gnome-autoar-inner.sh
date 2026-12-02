#!/bin/bash
set -e
cd /sources

echo "===PKG: gnome-autoar==="
rm -rf gnome-autoar-0.4.4
tar -xf gnome-autoar-0.4.4.tar.xz
cd gnome-autoar-0.4.4
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D vapi=true -D tests=false ..
ninja
ninja install
cd /sources
rm -rf gnome-autoar-0.4.4

echo "===GNOME-AUTOAR INSTALADO==="
