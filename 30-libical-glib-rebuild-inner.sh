#!/bin/bash
set -e
cd /sources

echo "===PKG: libical (rebuild com ICAL_GLIB+GOBJECT_INTROSPECTION)==="
rm -rf libical-3.0.18
tar -xf libical-3.0.18.tar.gz
cd libical-3.0.18
sed -i '/getKeywordValuesForLocale/s/NULL/""/' src/libical/icalrecur.c
mkdir build && cd build
cmake -D CMAKE_INSTALL_PREFIX=/usr   \
      -D CMAKE_INSTALL_LIBDIR=lib    \
      -D CMAKE_BUILD_TYPE=Release    \
      -D SHARED_ONLY=yes             \
      -D ICAL_BUILD_DOCS=false       \
      -D ICAL_BUILD_EXAMPLES=false   \
      -D GOBJECT_INTROSPECTION=true  \
      -D ICAL_GLIB_VAPI=true         \
      -D ICAL_GLIB=true              \
      -G Ninja ..
ninja
ninja install
cd /sources
rm -rf libical-3.0.18

echo "===LIBICAL-GLIB RECONSTRUIDO==="
