#!/bin/bash
set -e
cd /sources

echo "===PKG: libpng (ja instalado, pulando)==="
echo "===PKG: libjpeg-turbo (ja instalado, pulando)==="
echo "===PKG: freetype (ja instalado, pulando)==="
echo "===PKG: fontconfig (ja instalado, pulando)==="
echo "===PKG: harfbuzz (ja instalado, pulando)==="
echo "===PKG: fribidi (ja instalado, pulando)==="
echo "===PKG: pixman (ja instalado, pulando)==="
echo "===PKG: cairo (ja instalado, pulando)==="
echo "===PKG: pango (ja instalado, pulando)==="

echo "===PKG: shared-mime-info (ja instalado, pulando)==="

echo "===PKG: gdk-pixbuf==="
rm -rf gdk-pixbuf-2.42.12
tar -xf gdk-pixbuf-2.42.12.tar.xz
cd gdk-pixbuf-2.42.12
mkdir build && cd build
meson setup .. --prefix=/usr --libdir=/usr/lib --buildtype=release -D others=enabled -D man=false --wrap-mode=nofallback
ninja
ninja install
cd /sources
rm -rf gdk-pixbuf-2.42.12
gdk-pixbuf-query-loaders --update-cache || true

echo "===PKG: at-spi2-core==="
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

echo "===CAMADA GTK-FUNDACAO INSTALADA==="
