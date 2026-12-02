#!/bin/bash
set -e

STAGE=/iso-stage
mkdir -p "$STAGE/boot" "$STAGE/EFI/BOOT"

# --- imagem EFI (FAT) embutida, pro boot El Torito "no emulation" ---
rm -f "$STAGE/boot/efiboot.img"
dd if=/dev/zero of="$STAGE/boot/efiboot.img" bs=1M count=16 status=none
mkfs.fat -F 16 -n R2EFI "$STAGE/boot/efiboot.img" > /dev/null

EFI_MNT=/mnt/efiboot-tmp
mkdir -p "$EFI_MNT"
mount -o loop "$STAGE/boot/efiboot.img" "$EFI_MNT"
mkdir -p "$EFI_MNT/EFI/BOOT"
cp -v /boot/EFI/BOOT/BOOTX64.EFI "$EFI_MNT/EFI/BOOT/BOOTX64.EFI"
umount "$EFI_MNT"
rmdir "$EFI_MNT"

# copia tambem solta no ISO9660, pra robustez (alguns firmwares leem
# direto do filesystem do disco em vez do catalogo El Torito)
cp -v /boot/EFI/BOOT/BOOTX64.EFI "$STAGE/EFI/BOOT/BOOTX64.EFI"

# --- kernel + initramfs live ---
cp -v /boot/vmlinuz-6.18.60 "$STAGE/boot/vmlinuz-6.18.60"
cp -v /boot/initramfs-live.img "$STAGE/boot/initramfs-live.img"

# --- squashfs do sistema (ja construido na etapa anterior) ---
ls -la "$STAGE/system.squashfs"

echo "===ESTRUTURA DA ISO PRONTA==="
find "$STAGE" -maxdepth 3

echo "===GERANDO ISO COM XORRISO==="
rm -f /r2linux.iso
xorriso -as mkisofs \
  -iso-level 3 \
  -full-iso9660-filenames \
  -volid "R2LINUXLIVE" \
  -eltorito-alt-boot \
  -e boot/efiboot.img \
  -no-emul-boot \
  -isohybrid-gpt-basdat \
  -output /r2linux.iso \
  "$STAGE"

echo "===ISO OK==="
ls -la /r2linux.iso
