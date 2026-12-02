#!/bin/bash
set -e
cd /sources

echo "===PKG: NetworkManager (rebuild com introspection+polkit+crypto+libpsl)==="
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
      -D introspection=true       \
      -D polkit=true              \
      -D crypto=gnutls            \
      -D libpsl=true              \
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
cd /sources
rm -rf NetworkManager-1.48.8

echo "===NETWORKMANAGER RECONSTRUIDO==="
