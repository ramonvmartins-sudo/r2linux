#!/bin/bash
set -e
cd /sources

echo "===PKG: evolution-data-server==="
rm -rf evolution-data-server-3.52.4
tar -xf evolution-data-server-3.52.4.tar.xz
cd evolution-data-server-3.52.4
mkdir build && cd build
cmake -D CMAKE_INSTALL_PREFIX=/usr    \
      -D SYSCONF_INSTALL_DIR=/etc     \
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

echo "===EVOLUTION-DATA-SERVER INSTALADO==="
