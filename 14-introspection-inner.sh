#!/bin/bash
set -e
cd /sources

echo "===PKG: glib2+GI (ja instalado, pulando)==="

echo "===PKG: gdk-pixbuf (ja instalado, pulando)==="

echo "===PKG: harfbuzz (ja instalado, pulando)==="
echo "===PKG: pango (ja instalado, pulando)==="

echo "===PKG: at-spi2-core (rebuild com introspeccao, da o Atk-1.0.gir)==="
rm -rf at-spi2-core-2.52.0
tar -xf at-spi2-core-2.52.0.tar.xz
cd at-spi2-core-2.52.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D systemd_user_dir=/tmp ..
ninja
ninja install
rm -f /tmp/at-spi-dbus-bus.service
cd /sources
rm -rf at-spi2-core-2.52.0

echo "===PKG: gtk3 (rebuild com introspeccao habilitada)==="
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
      -D introspection=true
ninja
ninja install
gtk-query-immodules-3.0 --update-cache || true
glib-compile-schemas /usr/share/glib-2.0/schemas || true
cd /sources
rm -rf gtk+-3.24.43

echo "===PKG: gjs==="
rm -rf gjs-1.80.2
tar -xf gjs-1.80.2.tar.xz
cd gjs-1.80.2
mkdir gjs-build && cd gjs-build
source /root/.cargo/env
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release --wrap-mode=nofallback ..
ninja
ninja install
cd /sources
rm -rf gjs-1.80.2

echo "===INTROSPECCAO + GTK3 + GJS INSTALADOS==="
