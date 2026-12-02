#!/bin/bash
set -e
cd /sources

echo "===PKG: ibus==="
rm -rf ibus-1.5.30
tar -xf ibus-1.5.30.tar.gz
cd ibus-1.5.30
mkdir -p /usr/share/unicode/ucd
[ -e /usr/share/unicode/ucd/UnicodeData.txt ] || bsdtar -xf ../UCD.zip -C /usr/share/unicode/ucd
sed -e 's@/desktop/ibus@/org/freedesktop/ibus@g' \
    -i data/dconf/org.freedesktop.ibus.gschema.xml
if ! [ -e /usr/bin/gtkdocize ]; then
  sed '/docs/d;/GTK_DOC/d' -i Makefile.am configure.ac
fi
[ -f configure ] || SAVE_DIST_FILES=1 NOCONFIGURE=1 ./autogen.sh
PYTHON=python3                     \
./configure --prefix=/usr          \
            --sysconfdir=/etc      \
            --disable-python2      \
            --disable-appindicator \
            --disable-emoji-dict   \
            --disable-gtk2         \
            --disable-libnotify    \
            --disable-tests        \
            --disable-systemd-services
make
make install
gtk-query-immodules-3.0 --update-cache
cd /sources
rm -rf ibus-1.5.30

echo "===IBUS INSTALADO==="
