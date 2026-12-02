#!/bin/bash
set -e
cd /sources

build_cmake() {
  local name="$1" ver="$2"
  shift 2
  echo "===PKG: ${name}-${ver}==="
  rm -rf "${name}-${ver}"
  curl -sL -o "${name}-${ver}.tar.xz" "https://download.kde.org/stable/frameworks/6.31/${name}-${ver}.tar.xz"
  tar -xf "${name}-${ver}.tar.xz"
  cd "${name}-${ver}"
  mkdir build && cd build
  cmake -GNinja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_INSTALL_LIBDIR=/usr/lib \
    -DBUILD_TESTING=OFF \
    "$@" \
    ..
  cmake --build . --parallel 8
  cmake --install .
  cd /sources
  rm -rf "${name}-${ver}" "${name}-${ver}.tar.xz"
}

build_cmake kwidgetsaddons 6.31.0 -DBUILD_PYTHON_BINDINGS=OFF

echo "===KF6 CHAIN OK==="
