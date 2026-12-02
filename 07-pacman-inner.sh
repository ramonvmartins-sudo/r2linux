#!/bin/bash
set -e
cd /sources

echo "===PKG: libarchive==="
rm -rf libarchive-3.7.4
tar -xf libarchive-3.7.4.tar.xz
cd libarchive-3.7.4
./configure --prefix=/usr --disable-static --without-expat
make
make install
cd /sources
rm -rf libarchive-3.7.4

echo "===PKG: pacman==="
rm -rf pacman-v7.1.0
tar -xf pacman-7.1.0.tar.gz
cd pacman-v7.1.0
mkdir build && cd build
meson setup .. --prefix=/usr --libdir=/usr/lib --buildtype=release \
      -D curl=disabled -D gpgme=disabled -D doc=disabled \
      -D scriptlet-shell=/usr/bin/bash
ninja
ninja install

echo "===PKG: configuracao inicial do pacman==="
mkdir -pv /var/lib/pacman
mkdir -pv /etc/pacman.d
cat > /etc/pacman.conf << "EOF"
[options]
RootDir     = /
DBPath      = /var/lib/pacman/
CacheDir    = /var/cache/pacman/pkg/
LogFile     = /var/log/pacman.log
GPGDir      = /etc/pacman.d/gnupg/
HoldPkg     = pacman
Architecture = x86_64
SigLevel    = Never
LocalFileSigLevel = Never

# Esta instalacao NAO usa repositorios oficiais do Arch --
# e um gerenciador local, para pacotes construidos aqui via makepkg
# (PKGBUILDs locais ou do AUR) e integrados pelo wrapper hibrido.
EOF
mkdir -pv /var/cache/pacman/pkg

echo "===PACMAN INSTALADO COM SUCESSO==="
pacman --version
