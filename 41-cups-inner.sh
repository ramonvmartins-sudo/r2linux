#!/bin/bash
set -e
cd /sources

echo "===PKG: CUPS==="
id lp >/dev/null 2>&1 || useradd -c "Print Service User" -d /var/spool/cups -g lp -s /bin/false -u 9 lp
getent group lpadmin >/dev/null || groupadd -g 19 lpadmin

rm -rf cups-2.4.10
tar -xf cups-2.4.10-source.tar.gz
cd cups-2.4.10
sed -i 's#@CUPS_HTMLVIEW@#firefox#' desktop/cups.desktop.in
./configure --libdir=/usr/lib            \
            --with-rcdir=/tmp/cupsinit   \
            --with-rundir=/run/cups      \
            --with-system-groups=lpadmin \
            --with-docdir=/usr/share/cups/doc-2.4.10
make
make install
ln -svnf ../cups/doc-2.4.10 /usr/share/doc/cups-2.4.10
rm -rf /tmp/cupsinit
cd /sources
rm -rf cups-2.4.10

echo "===CUPS INSTALADO==="
