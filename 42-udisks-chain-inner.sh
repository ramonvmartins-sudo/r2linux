#!/bin/bash
set -e
cd /sources

echo "===PKG: libaio (ja instalado, pulando)==="
echo "===PKG: LVM2 (ja instalado, pulando)==="
echo "===PKG: json-c (ja instalado, pulando)==="
echo "===PKG: keyutils (ja instalado, pulando)==="

echo "===PKG: popt (ja instalado, pulando)==="
echo "===PKG: cryptsetup (ja instalado, pulando)==="

echo "===PKG: libnvme==="
rm -rf libnvme-1.10
tar -xf libnvme-1.10.tar.gz
cd libnvme-1.10
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D libdbus=auto ..
ninja
ninja install
cd /sources
rm -rf libnvme-1.10

echo "===PKG: libblockdev (rebuild, agora com crypto e nvme habilitados)==="
rm -rf libblockdev-3.1.1
tar -xf libblockdev-3.1.1.tar.gz
cd libblockdev-3.1.1
find -name Makefile.in -exec sed -i "s/-Werror//" {} \;
./configure --prefix=/usr --libdir=/usr/lib    \
            --sysconfdir=/etc  \
            --with-python3     \
            --without-escrow   \
            --without-gtk-doc  \
            --without-lvm      \
            --without-lvm_dbus \
            --without-nvdimm   \
            --without-tools    \
            --without-dm       \
            --without-mpath
make
make install
cd /sources
rm -rf libblockdev-3.1.1

echo "===PKG: UDisks==="
rm -rf udisks-2.10.1
tar -xf udisks-2.10.1.tar.bz2
cd udisks-2.10.1
./configure --prefix=/usr --libdir=/usr/lib        \
            --sysconfdir=/etc    \
            --localstatedir=/var \
            --disable-static     \
            --enable-available-modules
make
make install
cd /sources
rm -rf udisks-2.10.1

echo "===CADEIA UDISKS INSTALADA==="
