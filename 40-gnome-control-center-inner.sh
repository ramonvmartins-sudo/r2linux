#!/bin/bash
set -e
cd /sources

echo "===PKG: ModemManager (ja instalado, pulando)==="
echo "===PKG: libnma (ja instalado, pulando)==="

echo "===PKG: gnome-bluetooth (ja instalado, pulando)==="

echo "===PKG: jansson (ja instalado, pulando)==="
echo "===PKG: libtirpc (ja instalado, pulando)==="
echo "===PKG: rpcsvc-proto (ja instalado, pulando)==="
echo "===PKG: Parse::Yapp (ja instalado, pulando)==="

echo "===PKG: samba (so o cliente, usando --without-ad-dc)==="
rm -rf samba-4.20.4
tar -xf samba-4.20.4.tar.gz
cd samba-4.20.4
python3 -m venv pyvenv
./pyvenv/bin/pip3 install cryptography pyasn1 iso8601
PYTHON=$PWD/pyvenv/bin/python3             \
PATH=$PWD/pyvenv/bin:$PATH                 \
./configure                                \
    --prefix=/usr                          \
    --sysconfdir=/etc                      \
    --localstatedir=/var                   \
    --with-piddir=/run/samba               \
    --with-pammodulesdir=/usr/lib/security \
    --enable-fhs                           \
    --without-ad-dc                        \
    --without-systemd                      \
    --without-ldap                         \
    --without-ads                          \
    --with-system-mitkrb5                  \
    --disable-rpath-install
make
sed '1s@^.*$@#!/usr/bin/python3@' \
    -i ./bin/default/source4/scripting/bin/*.inst || true
rm -rf /usr/lib/python3.12/site-packages/samba
mkdir -p /run/lock
make install
install -v -m644 examples/smb.conf.default /etc/samba || true
sed -e "s;log file =.*;log file = /var/log/samba/%m.log;" \
    -e "s;path = /usr/spool/samba;path = /var/spool/samba;" \
    -i /etc/samba/smb.conf.default || true
cd /sources
rm -rf samba-4.20.4

echo "===PKG: gnome-control-center (build completo)==="
rm -rf gnome-control-center-46.4
tar -xf gnome-control-center-46.4.tar.xz
cd gnome-control-center-46.4
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf gnome-control-center-46.4

echo "===GNOME-CONTROL-CENTER INSTALADO==="
