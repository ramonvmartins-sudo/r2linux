#!/bin/bash
set -e
export PATH="/root/.cargo/bin:$PATH"
export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
export CARGO_HTTP_CAINFO=/etc/ssl/certs/ca-certificates.crt
cd /sources

echo "===PKG: make-ca (pulando fetch quebrado do hg.mozilla.org, bundle CA ja instalado manualmente)==="

echo "===PKG: librsvg (ja instalado, pulando)==="
echo "===PKG: adwaita-icon-theme (ja instalado, pulando)==="
echo "===PKG: gnome-menus (ja instalado, pulando)==="
echo "===PKG: libogg (ja instalado, pulando)==="
echo "===PKG: libvorbis (ja instalado, pulando)==="
echo "===PKG: libcanberra (ja instalado, pulando)==="

echo "===PKG: accountsservice (ja instalado, pulando)==="
echo "===PKG: upower (ja instalado, pulando)==="

echo "===PKG: gnome-session (ja instalado, pulando)==="

echo "===PKG: Linux-PAM==="
rm -rf Linux-PAM-1.6.1
tar -xf Linux-PAM-1.6.1.tar.xz
cd Linux-PAM-1.6.1
sed -e /service_DATA/d -i modules/pam_namespace/Makefile.am
autoreconf -fi
./configure --prefix=/usr                        \
            --sbindir=/usr/sbin                  \
            --sysconfdir=/etc                    \
            --libdir=/usr/lib                    \
            --enable-securedir=/usr/lib/security \
            --disable-doc                        \
            --docdir=/usr/share/doc/Linux-PAM-1.6.1
make
install -v -m755 -d /etc/pam.d
cat > /etc/pam.d/other << "EOF"
auth     required       pam_deny.so
account  required       pam_deny.so
password required       pam_deny.so
session  required       pam_deny.so
EOF
make install
chmod -v 4755 /usr/sbin/unix_chkpwd
install -vdm755 /etc/pam.d
cat > /etc/pam.d/system-account << "EOF"
# Begin /etc/pam.d/system-account

account   required    pam_unix.so

# End /etc/pam.d/system-account
EOF

cat > /etc/pam.d/system-auth << "EOF"
# Begin /etc/pam.d/system-auth

auth      required    pam_unix.so

# End /etc/pam.d/system-auth
EOF

cat > /etc/pam.d/system-session << "EOF"
# Begin /etc/pam.d/system-session

session   required    pam_unix.so

# End /etc/pam.d/system-session
EOF

cat > /etc/pam.d/system-password << "EOF"
# Begin /etc/pam.d/system-password

password  required    pam_unix.so       yescrypt shadow try_first_pass

# End /etc/pam.d/system-password
EOF

cat > /etc/pam.d/other << "EOF"
# Begin /etc/pam.d/other

auth        required        pam_warn.so
auth        required        pam_deny.so
account     required        pam_warn.so
account     required        pam_deny.so
password    required        pam_warn.so
password    required        pam_deny.so
session     required        pam_warn.so
session     required        pam_deny.so

# End /etc/pam.d/other
EOF
cd /sources
rm -rf Linux-PAM-1.6.1

echo "===PKG: gdm==="
groupadd -fg 21 gdm
id gdm >/dev/null 2>&1 || useradd -c "GDM Daemon Owner" -d /var/lib/gdm -u 21 \
        -g gdm -s /bin/false gdm
passwd -l gdm 2>/dev/null || true
rm -rf gdm-46.2
tar -xf gdm-46.2.tar.xz
cd gdm-46.2
mkdir build && cd build
meson setup ..                   \
      --prefix=/usr              \
      --buildtype=release        \
      -D gdm-xsession=true       \
      -D run-dir=/run/gdm        \
      -D logind-provider=systemd \
      -D default-pam-config=lfs  \
      -D systemd-journal=true    \
      -D systemdsystemunitdir=/usr/lib/systemd/system \
      -D systemduserunitdir=/usr/lib/systemd/user
ninja
ninja install
cd /sources
rm -rf gdm-46.2

echo "===GDM CHAIN INSTALADA==="
