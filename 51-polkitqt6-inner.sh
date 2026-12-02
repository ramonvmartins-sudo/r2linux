#!/bin/bash
set -e
cd /sources
rm -rf polkit-qt-1-0.201.1
curl -sLO https://download.kde.org/stable/polkit-qt-1/polkit-qt-1-0.201.1.tar.xz
tar -xf polkit-qt-1-0.201.1.tar.xz
cd polkit-qt-1-0.201.1
mkdir build && cd build
cmake -GNinja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DQT_MAJOR_VERSION=6 \
  -DBUILD_TESTING=OFF \
  ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf polkit-qt-1-0.201.1 polkit-qt-1-0.201.1.tar.xz
echo "===POLKITQT6 OK==="
