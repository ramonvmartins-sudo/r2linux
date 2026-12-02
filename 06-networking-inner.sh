#!/bin/bash
set -e
cd /sources

echo "===PKG: cmake (ja instalado, pulando)==="
echo "===PKG: libical (rebuild com libdir correto)==="
rm -f /usr/lib64/libical* /usr/lib64/pkgconfig/libical*
rm -rf libical-3.0.18
tar -xf libical-3.0.18.tar.gz
cd libical-3.0.18
sed -i '/getKeywordValuesForLocale/s/NULL/""/' src/libical/icalrecur.c
mkdir build && cd build
cmake -D CMAKE_INSTALL_PREFIX=/usr   \
      -D CMAKE_INSTALL_LIBDIR=lib    \
      -D CMAKE_BUILD_TYPE=Release    \
      -D SHARED_ONLY=yes             \
      -D ICAL_BUILD_DOCS=false       \
      -D ICAL_BUILD_EXAMPLES=false   \
      -D GOBJECT_INTROSPECTION=false \
      -D ICAL_GLIB_VAPI=false        \
      -D ICAL_GLIB=false             \
      ..
make
make install
cd /sources
rm -rf libical-3.0.18
echo "===PKG: libnl (ja instalado, pulando)==="
echo "===PKG: libndp (ja instalado, pulando)==="
echo "===PKG: python packaging (ja instalado, pulando)==="

echo "===PKG: pcre2 (ja instalado, pulando)==="

echo "===PKG: glib2 (ja instalado, pulando)==="

echo "===PKG: wpa_supplicant (ja instalado, pulando)==="

echo "===PKG: bluez (ja instalado, pulando)==="

echo "===PKG: libxml2 (ja instalado, pulando)==="
echo "===PKG: libxslt (ja instalado, pulando)==="

echo "===PKG: NetworkManager==="
rm -rf NetworkManager-1.48.8
tar -xf NetworkManager-1.48.8.tar.xz
cd NetworkManager-1.48.8
grep -rl '^#!.*python$' | xargs -r sed -i '1s/python/&3/'
mkdir build && cd build
CXXFLAGS+="-O2 -fPIC" meson setup .. \
      --prefix=/usr               \
      --libdir=/usr/lib           \
      --buildtype=release         \
      -D libaudit=no              \
      -D introspection=false      \
      -D polkit=false             \
      -D crypto=null              \
      -D libpsl=false             \
      -D concheck=false           \
      -D nm_cloud_setup=false     \
      -D nmtui=false              \
      -D ovs=false                \
      -D ppp=false                \
      -D selinux=false            \
      -D session_tracking=systemd \
      -D modem_manager=false      \
      -D systemdsystemunitdir=/usr/lib/systemd/system \
      -D systemd_journal=true     \
      -D qt=false
ninja
ninja install
mv -v /usr/share/doc/NetworkManager{,-1.48.8} 2>/dev/null || true
cat >> /etc/NetworkManager/NetworkManager.conf << "EOF"
[main]
plugins=keyfile
EOF
cat > /etc/NetworkManager/conf.d/dhcp.conf << "EOF"
[main]
dhcp=internal
EOF
groupadd -fg 86 netdev
cd /sources
rm -rf NetworkManager-1.48.8

echo "===PKG: enable services==="
systemctl enable NetworkManager.service
systemctl enable bluetooth.service

echo "===NETWORKING STACK INSTALADA COM SUCESSO==="
