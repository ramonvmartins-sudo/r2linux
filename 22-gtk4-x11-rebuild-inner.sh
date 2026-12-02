#!/bin/bash
set -e
cd /sources

echo "===PKG: gtk4 (rebuild com x11-backend=true)==="
rm -rf gtk-4.14.5
tar -xf gtk-4.14.5.tar.xz
cd gtk-4.14.5
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D broadway-backend=true \
            -D introspection=enabled \
            -D vulkan=disabled       \
            -D x11-backend=true      \
            -D wayland-backend=true  \
            -D media-gstreamer=disabled \
            ..
ninja
ninja install
cd /sources
rm -rf gtk-4.14.5

echo "===GTK4 RECONSTRUIDO COM X11==="
