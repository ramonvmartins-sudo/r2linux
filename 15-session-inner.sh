#!/bin/bash
set -e
cd /sources

echo "===PKG: gsettings-desktop-schemas (ja instalado, pulando)==="

echo "===PKG: dconf (ja instalado, pulando)==="
echo "===PKG: libxcvt (ja instalado, pulando)==="

echo "===PKG: libei (ja instalado, pulando)==="

echo "===PKG: polkit==="
rm -rf polkit-125
tar -xf polkit-125.tar.gz
cd polkit-125
groupadd -fg 27 polkitd
id polkitd >/dev/null 2>&1 || useradd -c "PolicyKit Daemon Owner" -d /etc/polkit-1 -u 27 -g polkitd -s /bin/false polkitd
sed -i '/systemd_sysusers_dir/s/^/#/' meson.build
mkdir build && cd build
meson setup ..                  \
      --prefix=/usr             \
      --libdir=/usr/lib         \
      --buildtype=release       \
      -D man=false              \
      -D js_engine=mozjs        \
      -D authfw=shadow          \
      -D tests=false
ninja
ninja install
cd /sources
rm -rf polkit-125

echo "===SESSAO (DCONF+POLKIT+LIBEI+LIBXCVT) INSTALADA==="
