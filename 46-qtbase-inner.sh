#!/bin/bash
set -e
cd /sources

echo "===PKG: qtbase 6.11.3==="
rm -rf qtbase-everywhere-src-6.11.3
curl -sL -o qtbase-6.11.3.tar.xz \
  https://download.qt.io/official_releases/qt/6.11/6.11.3/submodules/qtbase-everywhere-src-6.11.3.tar.xz
tar -xf qtbase-6.11.3.tar.xz
cd qtbase-everywhere-src-6.11.3
mkdir build && cd build
cmake -GNinja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DQT_FEATURE_openssl_linked=ON \
  -DQT_FEATURE_system_zlib=ON \
  -DQT_FEATURE_system_png=ON \
  -DQT_FEATURE_system_freetype=ON \
  -DQT_FEATURE_system_harfbuzz=ON \
  -DQT_FEATURE_system_pcre2=ON \
  -DQT_FEATURE_dbus=ON \
  -DQT_FEATURE_xcb=ON \
  -DQT_FEATURE_wayland=ON \
  -DQT_BUILD_TESTS=OFF \
  -DQT_BUILD_EXAMPLES=OFF \
  ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf qtbase-everywhere-src-6.11.3 qtbase-6.11.3.tar.xz
echo "===QTBASE OK==="
qmake6 --version 2>&1 || /usr/bin/qmake --version 2>&1 || true
