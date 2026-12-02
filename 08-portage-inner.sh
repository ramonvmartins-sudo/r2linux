#!/bin/bash
set -e
cd /sources/portage-3.0.83
mkdir -p build && cd build
meson setup .. --prefix=/usr -D system-wide=true
ninja
ninja install

echo "===PKG: configuracao inicial do portage==="
mkdir -pv /etc/portage
mkdir -pv /var/db/repos/gentoo/{metadata,profiles}
mkdir -pv /var/db/pkg
mkdir -pv /var/cache/distfiles

cat > /var/db/repos/gentoo/profiles/repo_name << "EOF"
gentoo
EOF
cat > /var/db/repos/gentoo/metadata/layout.conf << "EOF"
masters =
EOF
mkdir -pv /var/db/repos/gentoo/profiles/base
cat > /var/db/repos/gentoo/profiles/base/make.defaults << "EOF"
ARCH="amd64"
ACCEPT_KEYWORDS="amd64"
CHOST="x86_64-pc-linux-gnu"
EOF
ln -sfn base /var/db/repos/gentoo/profiles/default-base
echo "default-base" > /var/db/repos/gentoo/profiles/profiles.desc 2>/dev/null || true

cat > /etc/portage/make.conf << "EOF"
CHOST="x86_64-pc-linux-gnu"
ACCEPT_KEYWORDS="amd64"
FEATURES="-sandbox -usersandbox"
PORTDIR="/var/db/repos/gentoo"
DISTDIR="/var/cache/distfiles"
PKGDIR="/var/cache/binpkgs"
EOF

mkdir -pv /etc/portage/repos.conf
cat > /etc/portage/repos.conf/gentoo.conf << "EOF"
[DEFAULT]
main-repo = gentoo

[gentoo]
location = /var/db/repos/gentoo
EOF

echo "===PKG: usuario/grupo portage==="
getent group portage >/dev/null || groupadd -g 250 portage
id portage >/dev/null 2>&1 || useradd -u 250 -g portage -d /var/tmp/portage -s /bin/false portage
mkdir -pv /var/tmp/portage
chown portage:portage /var/tmp/portage

echo "===PKG: repositorio local (overlay) para pacotes customizados==="
mkdir -pv /var/db/repos/localrepo/{metadata,profiles}
echo "localrepo" > /var/db/repos/localrepo/profiles/repo_name
cat > /var/db/repos/localrepo/metadata/layout.conf << "EOF"
masters = gentoo
EOF
cat > /etc/portage/repos.conf/localrepo.conf << "EOF"
[localrepo]
location = /var/db/repos/localrepo
priority = 50
masters = gentoo
auto-sync = no
EOF
mkdir -pv /var/cache/binpkgs

python /usr/bin/true 2>/dev/null || ln -sfn python3 /usr/bin/python

echo "===PORTAGE INSTALADO==="
emerge --version 2>&1 || true
emerge --info 2>&1 | head -5 || true
