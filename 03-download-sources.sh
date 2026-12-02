#!/bin/bash
set -uo pipefail

cd /mnt/lfs/sources
cp /tmp/wget-list.txt .
cp /tmp/md5sums.txt .

echo "== Baixando $(wc -l < wget-list.txt) pacotes =="
wget -4 --input-file=wget-list.txt --continue --directory-prefix=/mnt/lfs/sources --tries=2 --timeout=15 2>&1

echo "== Verificando md5sums =="
md5sum -c md5sums.txt 2>&1 | grep -v ": OK" || echo "Todos os checksums OK"

chown -R lfs:lfs /mnt/lfs/sources
echo "== Download finalizado =="
du -sh /mnt/lfs/sources
