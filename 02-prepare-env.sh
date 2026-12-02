#!/bin/bash
set -euo pipefail

LFS=/mnt/lfs

echo "== Criando usuário/grupo lfs =="
getent group lfs >/dev/null || groupadd lfs
id lfs >/dev/null 2>&1 || useradd -s /bin/bash -g lfs -m -k /dev/null lfs
echo "lfs:lfs" | chpasswd

echo "== Estrutura de diretórios LFS =="
mkdir -pv $LFS/{etc,var,usr,tools}
for i in bin lib sbin; do
  mkdir -pv $LFS/usr/$i
  ln -sfv usr/$i $LFS/$i
done
case $(uname -m) in
  x86_64) mkdir -pv $LFS/lib64 ;;
esac
mkdir -pv $LFS/tools
mkdir -pv $LFS/sources
chmod -v a+wt $LFS/sources

ln -sfnv $LFS/tools /tools

chown -v lfs $LFS/tools
chown -v lfs $LFS/sources

echo "== .bash_profile e .bashrc do usuário lfs =="
cat > /home/lfs/.bash_profile <<'EOF'
exec env -i HOME=$HOME TERM=$TERM PS1='\u:\w\$ ' /bin/bash
EOF

cat > /home/lfs/.bashrc <<'EOF'
set +h
umask 022
LFS=/mnt/lfs
LC_ALL=POSIX
LFS_TGT=$(uname -m)-lfs-linux-gnu
PATH=/usr/bin
if [ ! -L /bin ]; then PATH=/bin:$PATH; fi
PATH=$LFS/tools/bin:$PATH
CONFIG_SITE=$LFS/usr/share/config.site
export LFS LC_ALL LFS_TGT PATH CONFIG_SITE
EOF

chown lfs:lfs /home/lfs/.bash_profile /home/lfs/.bashrc

echo "== Pronto =="
ls -la $LFS
id lfs
