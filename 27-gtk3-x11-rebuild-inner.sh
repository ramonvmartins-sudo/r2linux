#!/bin/bash
set -e
cd /sources

echo "===PKG: gtk3 (rebuild com x11_backend=true)==="
rm -rf gtk+-3.24.43
tar -xf gtk+-3.24.43.tar.xz
cd gtk+-3.24.43
mkdir build && cd build
meson setup ..            \
      --prefix=/usr       \
      --libdir=/usr/lib   \
      --buildtype=release \
      -D man=false        \
      -D broadway_backend=false \
      -D x11_backend=true \
      -D wayland_backend=true \
      -D introspection=true
ninja
ninja install
gtk-query-immodules-3.0 --update-cache || true
glib-compile-schemas /usr/share/glib-2.0/schemas || true
cd /sources
rm -rf gtk+-3.24.43

echo "===GTK3 RECONSTRUIDO COM X11==="
