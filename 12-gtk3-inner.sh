#!/bin/bash
set -e
cd /sources

echo "===PKG: libepoxy (ja instalado, pulando)==="
echo "===PKG: iso-codes (ja instalado, pulando)==="

echo "===PKG: libxkbcommon (ja instalado, pulando)==="
echo "===PKG: graphene (ja instalado, pulando)==="

echo "===PKG: gtk3==="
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
      -D x11_backend=false \
      -D wayland_backend=true \
      -D introspection=false
ninja
ninja install
gtk-query-immodules-3.0 --update-cache || true
glib-compile-schemas /usr/share/glib-2.0/schemas || true
cd /sources
rm -rf gtk+-3.24.43

echo "===GTK3 INSTALADO==="
