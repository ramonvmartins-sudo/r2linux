#!/bin/bash
set -e
cd /sources

echo "===PKG: colord (rebuild com vapi=true, systemd=true)==="
rm -rf colord-1.4.7
tar -xf colord-1.4.7.tar.xz
cd colord-1.4.7
patch -Np1 -i ../colord-1.4.7-upstream_fixes-1.patch
getent group colord >/dev/null || groupadd -g 71 colord
id colord >/dev/null 2>&1 || useradd -c "Color Daemon Owner" -d /var/lib/colord -u 71 \
        -g colord -s /bin/false colord
mkdir build && cd build
meson setup ..                  \
      --prefix=/usr             \
      --libdir=/usr/lib         \
      --buildtype=release       \
      -D daemon_user=colord     \
      -D vapi=true              \
      -D systemd=true           \
      -D libcolordcompat=true   \
      -D argyllcms_sensor=false \
      -D bash_completion=false  \
      -D docs=false             \
      -D man=false
ninja
ninja install
cd /sources
rm -rf colord-1.4.7

echo "===COLORD RECONSTRUIDO COM VAPI==="
