#!/bin/bash
set -e
cd /sources

echo "===PKG: sqlite (ja instalado, pulando)==="
echo "===PKG: lcms2 (ja instalado, pulando)==="

echo "===PKG: libusb (ja instalado, pulando)==="
echo "===PKG: json-glib (ja instalado, pulando)==="

echo "===PKG: libgusb (ja instalado, pulando)==="

echo "===PKG: libgudev (ja instalado, pulando)==="

echo "===PKG: colord==="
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
      -D vapi=false             \
      -D systemd=false          \
      -D libcolordcompat=true   \
      -D argyllcms_sensor=false \
      -D bash_completion=false  \
      -D docs=false             \
      -D man=false
ninja
ninja install
cd /sources
rm -rf colord-1.4.7

echo "===PKG: mutter (meson setup only, para descobrir proximo bloqueio)==="
rm -rf mutter-46.4
tar -xf mutter-46.4.tar.xz
cd mutter-46.4
mkdir build && cd build
set +e
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D tests=false -D profiler=false .. 2>&1 | tee /tmp/mutter-meson.log
MESON_RC=$?
set -e
echo "MESON_SETUP_RC=${MESON_RC}"

echo "===LIBUSB+JSONGLIB+LIBGUSB+COLORD INSTALADOS, MUTTER MESON TESTADO==="
