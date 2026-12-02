#!/bin/bash
set -e
cd /sources

build() {
  local name="$1" ver="$2"
  echo "===PKG: ${name}-${ver}==="
  rm -rf "${name}-${ver}"
  curl -sO "https://xorg.freedesktop.org/archive/individual/lib/${name}-${ver}.tar.xz"
  tar -xf "${name}-${ver}.tar.xz"
  cd "${name}-${ver}"
  ./configure --prefix=/usr
  make -j$(nproc)
  make install
  cd /sources
  rm -rf "${name}-${ver}" "${name}-${ver}.tar.xz"
}

build xcb-util-image 0.4.1
build xcb-util-keysyms 0.4.1
build xcb-util-renderutil 0.3.10
build xcb-util-wm 0.4.2
build xcb-util-cursor 0.1.6

echo "===XCB-UTIL CHAIN OK==="
pkg-config --exists xcb-cursor && echo "xcb-cursor: OK"
