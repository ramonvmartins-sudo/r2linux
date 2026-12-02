#!/bin/bash
set -e
cd /sources
rm -rf qttools-everywhere-src-6.11.3
curl -sL -o qttools-6.11.3.tar.xz \
  https://download.qt.io/official_releases/qt/6.11/6.11.3/submodules/qttools-everywhere-src-6.11.3.tar.xz
tar -xf qttools-6.11.3.tar.xz
cd qttools-everywhere-src-6.11.3
mkdir build && cd build
qt-configure-module ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf qttools-everywhere-src-6.11.3 qttools-6.11.3.tar.xz
echo "===QTTOOLS OK==="
