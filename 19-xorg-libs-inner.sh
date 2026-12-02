#!/bin/bash
set -e
cd /sources

export XORG_PREFIX="/usr"
export XORG_CONFIG="--prefix=$XORG_PREFIX --sysconfdir=/etc --localstatedir=/var --disable-static"

build_autotools() {
  local pkgdir="$1"; shift
  cd "/sources/$pkgdir"
  ./configure $XORG_CONFIG "$@"
  make
  make install
  cd /sources
  rm -rf "$pkgdir"
}

echo "===PKG: libXau==="
rm -rf libXau-1.0.11
tar -xf libXau-1.0.11.tar.xz
build_autotools libXau-1.0.11

echo "===PKG: libXdmcp==="
rm -rf libXdmcp-1.1.5
tar -xf libXdmcp-1.1.5.tar.xz
build_autotools libXdmcp-1.1.5 --docdir=/usr/share/doc/libXdmcp-1.1.5

echo "===PKG: xcb-proto==="
rm -rf xcb-proto-1.17.0
tar -xf xcb-proto-1.17.0.tar.xz
cd xcb-proto-1.17.0
PYTHON=python3 ./configure $XORG_CONFIG
make install
cd /sources
rm -rf xcb-proto-1.17.0

echo "===PKG: libxcb==="
rm -rf libxcb-1.17.0
tar -xf libxcb-1.17.0.tar.xz
cd libxcb-1.17.0
./configure $XORG_CONFIG --without-doxygen --docdir='${datadir}'/doc/libxcb-1.17.0
LC_ALL=en_US.UTF-8 make
make install
cd /sources
rm -rf libxcb-1.17.0

echo "===PKG: libxkbcommon (rebuild com suporte x11/xcb)==="
rm -rf libxkbcommon-1.7.0
tar -xf libxkbcommon-1.7.0.tar.xz
cd libxkbcommon-1.7.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf libxkbcommon-1.7.0

echo "===PKG: libX11==="
rm -rf libX11-1.8.10
tar -xf libX11-1.8.10.tar.xz
build_autotools libX11-1.8.10 --docdir=/usr/share/doc/libX11-1.8.10

echo "===PKG: libXext==="
rm -rf libXext-1.3.6
tar -xf libXext-1.3.6.tar.xz
build_autotools libXext-1.3.6 --docdir=/usr/share/doc/libXext-1.3.6

echo "===PKG: libXfixes==="
rm -rf libXfixes-6.0.1
tar -xf libXfixes-6.0.1.tar.xz
build_autotools libXfixes-6.0.1 --docdir=/usr/share/doc/libXfixes-6.0.1

echo "===PKG: libXrender==="
rm -rf libXrender-0.9.11
tar -xf libXrender-0.9.11.tar.xz
build_autotools libXrender-0.9.11 --docdir=/usr/share/doc/libXrender-0.9.11

echo "===PKG: libXcursor==="
rm -rf libXcursor-1.2.2
tar -xf libXcursor-1.2.2.tar.xz
build_autotools libXcursor-1.2.2 --docdir=/usr/share/doc/libXcursor-1.2.2

echo "===PKG: libXcomposite==="
rm -rf libXcomposite-0.4.6
tar -xf libXcomposite-0.4.6.tar.xz
build_autotools libXcomposite-0.4.6 --docdir=/usr/share/doc/libXcomposite-0.4.6

echo "===PKG: libXdamage==="
rm -rf libXdamage-1.1.6
tar -xf libXdamage-1.1.6.tar.xz
build_autotools libXdamage-1.1.6 --docdir=/usr/share/doc/libXdamage-1.1.6

echo "===PKG: libXi==="
rm -rf libXi-1.8.1
tar -xf libXi-1.8.1.tar.xz
build_autotools libXi-1.8.1 --docdir=/usr/share/doc/libXi-1.8.1

echo "===PKG: libXinerama==="
rm -rf libXinerama-1.1.5
tar -xf libXinerama-1.1.5.tar.xz
build_autotools libXinerama-1.1.5 --docdir=/usr/share/doc/libXinerama-1.1.5

echo "===PKG: libXrandr==="
rm -rf libXrandr-1.5.4
tar -xf libXrandr-1.5.4.tar.xz
build_autotools libXrandr-1.5.4 --docdir=/usr/share/doc/libXrandr-1.5.4

echo "===PKG: libXtst==="
rm -rf libXtst-1.2.5
tar -xf libXtst-1.2.5.tar.xz
build_autotools libXtst-1.2.5 --docdir=/usr/share/doc/libXtst-1.2.5

echo "===PKG: libxkbfile==="
rm -rf libxkbfile-1.1.3
tar -xf libxkbfile-1.1.3.tar.xz
build_autotools libxkbfile-1.1.3 --docdir=/usr/share/doc/libxkbfile-1.1.3

echo "===PKG: xkeyboard-config==="
rm -rf xkeyboard-config-2.42
tar -xf xkeyboard-config-2.42.tar.xz
cd xkeyboard-config-2.42
mkdir build && cd build
meson setup --prefix=/usr --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf xkeyboard-config-2.42

/sbin/ldconfig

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

echo "===XORG LIBRARIES INSTALADAS, MUTTER MESON TESTADO==="
