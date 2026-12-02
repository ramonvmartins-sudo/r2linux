#!/bin/bash
set -e
cd /sources

echo "===PKG: mtdev==="
rm -rf mtdev-1.1.7
tar -xf mtdev-1.1.7.tar.bz2
cd mtdev-1.1.7
./configure --prefix=/usr --disable-static
make
make install
cd /sources
rm -rf mtdev-1.1.7

echo "===PKG: libevdev==="
rm -rf libevdev-1.13.2
tar -xf libevdev-1.13.2.tar.xz
cd libevdev-1.13.2
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D documentation=disabled ..
ninja
ninja install
cd /sources
rm -rf libevdev-1.13.2

echo "===PKG: libinput==="
rm -rf libinput-1.26.1
tar -xf libinput-1.26.1.tar.gz
cd libinput-1.26.1
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
      -D debug-gui=false -D tests=false -D libwacom=false -D udev-dir=/usr/lib/udev ..
ninja
ninja install
cd /sources
rm -rf libinput-1.26.1

echo "===PKG: pipewire==="
rm -rf pipewire-1.2.3
tar -xf pipewire-1.2.3.tar.bz2
cd pipewire-1.2.3
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D session-managers="[]" ..
ninja
ninja install
cd /sources
rm -rf pipewire-1.2.3

echo "===INPUT + PIPEWIRE INSTALADOS==="
