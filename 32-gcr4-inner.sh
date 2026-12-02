#!/bin/bash
set -e
cd /sources

echo "===PKG: gcr4==="
rm -rf gcr-4.3.0
tar -xf gcr-4.3.0.tar.xz
cd gcr-4.3.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D gtk_doc=false -D gpg_path=/usr/bin/gpg ..
ninja
ninja install
cd /sources
rm -rf gcr-4.3.0

echo "===GCR4 INSTALADO==="
