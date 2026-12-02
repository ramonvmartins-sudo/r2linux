#!/bin/bash
set -euo pipefail

DISK=/dev/sde

echo "== Zerando tabela de partição antiga em $DISK =="
wipefs -a "$DISK"
sgdisk --zap-all "$DISK"

echo "== Criando GPT: ESP 1GiB + swap 8GiB + root (resto) =="
sgdisk -n1:0:+1GiB -t1:ef00 -c1:"EFI" "$DISK"
sgdisk -n2:0:+8GiB  -t2:8200 -c2:"swap" "$DISK"
sgdisk -n3:0:0      -t3:8300 -c3:"root" "$DISK"

partprobe "$DISK"
sleep 2

echo "== Formatando =="
mkfs.vfat -F32 -n EFI "${DISK}1"
mkswap -L swap "${DISK}2"
mkfs.ext4 -L lfsroot "${DISK}3"

echo "== Montando em /mnt/lfs =="
mkdir -p /mnt/lfs
mount "${DISK}3" /mnt/lfs
mkdir -p /mnt/lfs/boot
mount "${DISK}1" /mnt/lfs/boot
swapon "${DISK}2"

mkdir -p /mnt/lfs/sources
chmod 1777 /mnt/lfs/sources

echo "== Resultado =="
lsblk "$DISK"
df -h /mnt/lfs /mnt/lfs/boot
