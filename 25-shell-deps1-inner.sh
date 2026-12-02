#!/bin/bash
set -e
cd /sources

echo "===PKG: libgpg-error (ja instalado, pulando)==="
echo "===PKG: libgcrypt (ja instalado, pulando)==="
echo "===PKG: libtasn1 (ja instalado, pulando)==="
echo "===PKG: p11-kit (ja instalado, pulando)==="

echo "===PKG: nspr (ja instalado, pulando)==="
echo "===PKG: nss (ja instalado, pulando)==="

echo "===PKG: vala (ja instalado, pulando)==="

echo "===PKG: libsecret (ja instalado, pulando)==="

echo "===PKG: libsass+sassc (ja instalado, pulando)==="

echo "===PKG: gcr==="
rm -rf gcr-3.41.2
tar -xf gcr-3.41.2.tar.xz
cd gcr-3.41.2
sed -i 's:"/desktop:"/org:' schema/*.xml
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D gtk_doc=false -D ssh_agent=false -D gpg_path=/usr/bin/gpg ..
ninja
ninja install
cd /sources
rm -rf gcr-3.41.2

echo "===CRYPTO+GCR CHAIN INSTALADA==="
