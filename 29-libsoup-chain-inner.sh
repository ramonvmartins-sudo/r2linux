#!/bin/bash
set -e
cd /sources

echo "===PKG: nettle (ja instalado, pulando)==="
echo "===PKG: libunistring (ja instalado, pulando)==="

echo "===PKG: gnutls (ja instalado, pulando)==="
echo "===PKG: libidn2 (ja instalado, pulando)==="
echo "===PKG: libpsl (ja instalado, pulando)==="
echo "===PKG: glib-networking (ja instalado, pulando)==="
echo "===PKG: nghttp2 (ja instalado, pulando)==="
echo "===PKG: libsoup3 (ja instalado, pulando)==="

echo "===PKG: geocode-glib (ja instalado, pulando)==="
echo "===PKG: libgweather (ja instalado, pulando)==="

echo "===PKG: evolution-data-server==="
rm -rf evolution-data-server-3.52.4
tar -xf evolution-data-server-3.52.4.tar.xz
cd evolution-data-server-3.52.4
mkdir build && cd build
cmake -D CMAKE_INSTALL_PREFIX=/usr    \
      -D CMAKE_INSTALL_LIBDIR=lib     \
      -D SYSCONF_INSTALL_DIR=/etc     \
      -D ENABLE_OAUTH2_WEBKITGTK=OFF  \
      -D ENABLE_OAUTH2_WEBKITGTK4=OFF \
      -D ENABLE_GOA=OFF               \
      -D ENABLE_CANBERRA=OFF          \
      -D ENABLE_VALA_BINDINGS=ON      \
      -D ENABLE_INSTALLED_TESTS=OFF   \
      -D WITH_OPENLDAP=OFF            \
      -D WITH_KRB5=OFF                \
      -D ENABLE_INTROSPECTION=ON      \
      -D ENABLE_GTK_DOC=OFF           \
      -D WITH_LIBDB=OFF               \
      -D WITH_SYSTEMDUSERUNITDIR=no   \
      -W no-dev -G Ninja ..
ninja
ninja install
cd /sources
rm -rf evolution-data-server-3.52.4

echo "===LIBSOUP CHAIN + EVOLUTION-DATA-SERVER INSTALADOS==="
