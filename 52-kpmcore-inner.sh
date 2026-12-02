#!/bin/bash
set -e
cd /sources/kpmcore-26.08.3
rm -rf build
mkdir build && cd build
cmake -GNinja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DBUILD_TESTING=OFF \
  ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf kpmcore-26.08.3 kpmcore-26.08.3.tar.gz
echo "===KPMCORE OK==="
