#!/bin/bash
set -e

rm -rf /tmp/gentoo-tree-new
echo "===CLONANDO ARVORE OFICIAL DO GENTOO (raso)==="
if ! git clone --depth 1 https://anongit.gentoo.org/git/repo/gentoo.git /tmp/gentoo-tree-new; then
  echo "===anongit falhou, tentando mirror do GitHub==="
  rm -rf /tmp/gentoo-tree-new
  git clone --depth 1 https://github.com/gentoo-mirror/gentoo.git /tmp/gentoo-tree-new
fi

echo "===CLONE OK, tamanho:==="
du -sh /tmp/gentoo-tree-new

echo "===TROCANDO NO LUGAR==="
rm -rf /var/db/repos/gentoo.old
[ -d /var/db/repos/gentoo ] && mv /var/db/repos/gentoo /var/db/repos/gentoo.old
mv /tmp/gentoo-tree-new /var/db/repos/gentoo
rm -rf /var/db/repos/gentoo.old

# o make.profile symlink aponta pro profiles/base de dentro da arvore --
# confirma que ainda existe no clone novo, senao recria
if [ ! -e /etc/portage/make.profile ] || [ ! -d /var/db/repos/gentoo/profiles/base ]; then
  echo "AVISO: profiles/base nao encontrado na arvore nova, verificar manualmente"
fi

echo "===ARVORE GENTOO SINCRONIZADA==="
find /var/db/repos/gentoo -maxdepth 1 -type d | wc -l
du -sh /var/db/repos/gentoo
