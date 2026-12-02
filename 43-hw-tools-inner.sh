#!/bin/bash
set -e
cd /sources

echo "===PKG: hwdata==="
rm -rf hwdata-0.385
tar -xf hwdata-0.385.tar.gz
cd hwdata-0.385
./configure --prefix=/usr --disable-blacklist
make install
cd /sources
rm -rf hwdata-0.385

echo "===PKG: pciutils==="
rm -rf pciutils-3.13.0
tar -xf pciutils-3.13.0.tar.gz
cd pciutils-3.13.0
sed -r '/INSTALL/{/PCI_IDS|update-pciids /d; s/update-pciids.8//}' \
    -i Makefile
make PREFIX=/usr                \
     SHAREDIR=/usr/share/hwdata \
     SHARED=yes
make PREFIX=/usr                \
     SHAREDIR=/usr/share/hwdata \
     SHARED=yes                 \
     install install-lib
chmod -v 755 /usr/lib/libpci.so
cd /sources
rm -rf pciutils-3.13.0

echo "===PKG: usbutils==="
rm -rf usbutils-017
tar -xf usbutils-017.tar.xz
cd usbutils-017
./configure --prefix=/usr --libdir=/usr/lib --datadir=/usr/share/hwdata
make
make install
cd /sources
rm -rf usbutils-017

echo "===HW TOOLS INSTALADAS==="
