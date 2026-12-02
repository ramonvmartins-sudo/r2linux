#!/bin/bash
set -e
cd /sources

echo "===PKG: gnome-shell (meson setup only, para descobrir bloqueios)==="
rm -rf gnome-shell-46.4
tar -xf gnome-shell-46.4.tar.xz
cd gnome-shell-46.4
mkdir build && cd build
set +e
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release \
            -D systemd=true \
            -D tests=false  \
            .. 2>&1 | tee /tmp/gnome-shell-meson.log
MESON_RC=$?
set -e
echo "MESON_SETUP_RC=${MESON_RC}"

echo "===GNOME-SHELL MESON TESTADO==="
