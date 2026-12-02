#!/bin/bash
set -e
cd /sources
rm -rf qtsvg-everywhere-src-6.11.3
curl -sL -o qtsvg-6.11.3.tar.xz \
  https://download.qt.io/official_releases/qt/6.11/6.11.3/submodules/qtsvg-everywhere-src-6.11.3.tar.xz
tar -xf qtsvg-6.11.3.tar.xz
cd qtsvg-everywhere-src-6.11.3
mkdir build && cd build
qt-configure-module ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf qtsvg-everywhere-src-6.11.3 qtsvg-6.11.3.tar.xz
echo "===QTSVG OK==="
