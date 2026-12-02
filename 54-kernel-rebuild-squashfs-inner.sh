#!/bin/bash
set -e
cd /usr/src/linux-6.18.60

./scripts/config --enable CONFIG_SQUASHFS
./scripts/config --enable CONFIG_SQUASHFS_XZ
./scripts/config --enable CONFIG_SQUASHFS_ZSTD
./scripts/config --enable CONFIG_SQUASHFS_FILE_DIRECT
./scripts/config --enable CONFIG_OVERLAY_FS
./scripts/config --enable CONFIG_OVERLAY_FS_REDIRECT_DIR

make olddefconfig

echo "===CONFIG RESULTANTE==="
grep -E "CONFIG_SQUASHFS|CONFIG_OVERLAY_FS" .config

make -j$(nproc)

KVER=6.18.60
cp -v arch/x86/boot/bzImage /boot/vmlinuz-${KVER}
make modules_install

echo "===KERNEL REBUILD OK==="
