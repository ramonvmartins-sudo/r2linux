#!/bin/bash
set -e
cd /sources

echo "===PKG: alsa-lib (ja instalado, pulando)==="
echo "===PKG: libnotify (ja instalado, pulando)==="

echo "===PKG: GeoClue (ja instalado, pulando)==="
echo "===PKG: curl (ja instalado, pulando)==="
echo "===PKG: libxmlb (ja instalado, pulando)==="
echo "===PKG: libyaml (ja instalado, pulando)==="

echo "===PKG: docbook-xsl-nons (ja instalado, pulando)==="

echo "===PKG: AppStream (ja instalado, pulando)==="
echo "===PKG: libatasmart (ja instalado, pulando)==="

echo "===PKG: libbytesize (ja instalado, pulando)==="
echo "===PKG: libblockdev (ja instalado, pulando)==="

echo "===PKG: UDisks (pulado: nao e dependencia de build do gnome-control-center, so puxaria cryptsetup/LVM2 sem necessidade)==="

echo "===PKG: libgtop==="
rm -rf libgtop-2.41.3
tar -xf libgtop-2.41.3.tar.xz
cd libgtop-2.41.3
./configure --prefix=/usr --libdir=/usr/lib --disable-static
make
make install
cd /sources
rm -rf libgtop-2.41.3

echo "===PKG: CrackLib==="
rm -rf cracklib-2.10.2
tar -xf cracklib-2.10.2.tar.xz
cd cracklib-2.10.2
./configure --prefix=/usr --libdir=/usr/lib \
            --disable-static \
            --with-default-dict=/usr/lib/cracklib/pw_dict
make
make install
install -v -m644 -D ../cracklib-words-2.10.2.xz /usr/share/dict/cracklib-words.xz
unxz -fv /usr/share/dict/cracklib-words.xz
ln -v -sf cracklib-words /usr/share/dict/words
echo $(hostname) >> /usr/share/dict/cracklib-extra-words
install -v -m755 -d /usr/lib/cracklib
create-cracklib-dict /usr/share/dict/cracklib-words /usr/share/dict/cracklib-extra-words
cd /sources
rm -rf cracklib-2.10.2

echo "===PKG: libpwquality==="
rm -rf libpwquality-1.4.5
tar -xf libpwquality-1.4.5.tar.bz2
cd libpwquality-1.4.5
./configure --prefix=/usr --libdir=/usr/lib        \
            --disable-static                   \
            --with-securedir=/usr/lib/security \
            --disable-python-bindings
make
make install
cd /sources
rm -rf libpwquality-1.4.5

echo "===PKG: gsound==="
rm -rf gsound-1.0.3
tar -xf gsound-1.0.3.tar.xz
cd gsound-1.0.3
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf gsound-1.0.3

echo "===PKG: libadwaita==="
rm -rf libadwaita-1.5.3
tar -xf libadwaita-1.5.3.tar.xz
cd libadwaita-1.5.3
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release ..
ninja
ninja install
cd /sources
rm -rf libadwaita-1.5.3

echo "===PKG: colord-gtk (ja instalado, pulando)==="
echo "===PKG: rest (ja instalado, pulando)==="
echo "===PKG: krb5 (ja instalado, pulando)==="
echo "===PKG: gnome-online-accounts (ja instalado, pulando)==="
echo "===PKG: tecla (ja instalado, pulando)==="

echo "===PKG: gnome-settings-daemon==="
rm -rf gnome-settings-daemon-46.0
tar -xf gnome-settings-daemon-46.0.tar.xz
cd gnome-settings-daemon-46.0
mkdir build && cd build
meson setup --prefix=/usr --libdir=/usr/lib --buildtype=release -D systemd=true -D cups=false -D wwan=false ..
ninja
ninja install
cd /sources
rm -rf gnome-settings-daemon-46.0

echo "===CADEIA GNOME-CONTROL-CENTER (deps) INSTALADA==="
