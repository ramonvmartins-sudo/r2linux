#!/bin/bash
set -e
cd /sources

echo "===PKG: yaml-cpp-0.8.0==="
rm -rf yaml-cpp-0.8.0
curl -sL -o yaml-cpp-0.8.0.tar.gz https://github.com/jbeder/yaml-cpp/archive/refs/tags/0.8.0.tar.gz
tar -xf yaml-cpp-0.8.0.tar.gz
cd yaml-cpp-0.8.0
mkdir build && cd build
cmake -GNinja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DYAML_BUILD_SHARED_LIBS=ON \
  -DYAML_CPP_BUILD_TESTS=OFF \
  ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf yaml-cpp-0.8.0 yaml-cpp-0.8.0.tar.gz
echo "===YAML-CPP OK==="

echo "===PKG: calamares-3.3.14==="
cd /sources/calamares-3.3.14
rm -rf build
mkdir build && cd build
cmake -GNinja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DWITH_QML=OFF \
  -DBUILD_TESTING=OFF \
  -DINSTALL_POLKIT=ON \
  ..
cmake --build . --parallel 8
cmake --install .
cd /sources
rm -rf calamares-3.3.14 calamares-3.3.14.tar.gz
echo "===CALAMARES OK==="
