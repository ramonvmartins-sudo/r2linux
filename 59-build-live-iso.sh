#!/bin/bash
# Reconstroi a ISO live do R2 Linux (base Arch) do zero, num comando so.
# Roda DE DENTRO do chroot (via: arch-chroot /mnt/r2linux /home/ramon-mnt/... ou
# copiado pro chroot antes). Precisa de squashfs-tools, dosfstools, mtools,
# xorriso e do preset mkinitcpio-r2live (mkinitcpio-r2live.conf + r2live.preset,
# ja instalados em /etc) com o hook "archiso" (pacote mkinitcpio-archiso).
set -euo pipefail

BUILD=/root/r2live-build
OUT="$BUILD/out/r2linux-live-amd64.iso"
ARCHISOLABEL="R2LINUXLIVE"
ARCHISOBASEDIR="r2linux"

rm -rf "$BUILD"
mkdir -p "$BUILD/efi-stage/EFI/BOOT" "$BUILD/efi-stage/loader/entries" "$BUILD/out"

echo "== [1/4] initramfs live (mkinitcpio -p r2live) =="
mkinitcpio -p r2live

echo "== [2/4] squashfs do sistema completo =="
# etc/fstab excluido de proposito: e o fstab do sistema INSTALADO (UUIDs
# reais do disco, "/" como ext4) -- no ambiente live a raiz de verdade e
# um overlay, nao ext4, e nenhum daqueles UUIDs existe. Com esse fstab
# dentro do squashfs, o systemd tenta remontar "/" com opcoes de ext4
# sobre o overlay e falha ("Failed to start Remount Root and Kernel File
# Systems"), travando o boot. Sem fstab nenhum, o systemd so pula esse
# passo (comportamento normal, mesmo de qualquer chroot/container sem
# fstab). Nao afeta o sistema INSTALADO depois -- o modulo fstab do
# Calamares gera um fstab novo pro disco de destino na hora da instalacao.
#
# Arvore do Gentoo (~600MB) e distfiles tambem ficam de fora: o Surface
# baixa a arvore na primeira vez que precisar (ensure_gentoo_tree).
#
# Chave do pacman e machine-id nunca vao na ISO: seriam iguais em todas as
# copias (com a chave privada, alguem poderia assinar pacote falso aceito
# por toda instalacao). O r2-pacman-init.service gera a chave no boot e o
# systemd gera o machine-id.
mksquashfs / "$BUILD/airootfs.sfs" \
  -comp zstd -Xcompression-level 19 -b 1M \
  -wildcards \
  -e proc sys dev run tmp sources "var/tmp" "var/cache/pacman/pkg" \
  -e "boot/EFI" "boot/loader" \
  -e "root/r2live-build" \
  -e "etc/fstab" \
  -e "var/db/repos/gentoo" "var/cache/distfiles" \
  -e "etc/pacman.d/gnupg" "etc/machine-id" \
  -noappend

echo "== [3/4] imagem EFI (systemd-boot + loader + kernel + initramfs live) =="
dd if=/dev/zero of="$BUILD/efiboot.img" bs=1M count=160 status=none
mkfs.fat -F 32 -n R2EFI "$BUILD/efiboot.img" > /dev/null

cp "/boot/EFI/BOOT/BOOTX64.EFI" "$BUILD/efi-stage/EFI/BOOT/BOOTX64.EFI"
cp "/boot/vmlinuz-linux" "$BUILD/efi-stage/vmlinuz-linux"
cp "$BUILD/initramfs-r2live.img" "$BUILD/efi-stage/initramfs-r2live.img"

cat > "$BUILD/efi-stage/loader/loader.conf" << EOF
default r2live.conf
timeout 3
console-mode max
EOF

cat > "$BUILD/efi-stage/loader/entries/r2live.conf" << EOF
title   R2 Linux (live)
linux   /vmlinuz-linux
initrd  /initramfs-r2live.img
options archisolabel=${ARCHISOLABEL} archisobasedir=${ARCHISOBASEDIR} copytoram=n cow_spacesize=2G quiet
EOF

mmd -i "$BUILD/efiboot.img" ::EFI ::EFI/BOOT ::loader ::loader/entries
mcopy -i "$BUILD/efiboot.img" "$BUILD/efi-stage/EFI/BOOT/BOOTX64.EFI" ::EFI/BOOT/BOOTX64.EFI
mcopy -i "$BUILD/efiboot.img" "$BUILD/efi-stage/vmlinuz-linux" ::vmlinuz-linux
mcopy -i "$BUILD/efiboot.img" "$BUILD/efi-stage/initramfs-r2live.img" ::initramfs-r2live.img
mcopy -i "$BUILD/efiboot.img" "$BUILD/efi-stage/loader/loader.conf" ::loader/loader.conf
mcopy -i "$BUILD/efiboot.img" "$BUILD/efi-stage/loader/entries/r2live.conf" ::loader/entries/r2live.conf

echo "== [4/4] montando a estrutura da ISO e gerando com xorriso =="
STAGE="$BUILD/iso-stage"
mkdir -p "$STAGE/boot" "$STAGE/EFI/BOOT" "$STAGE/${ARCHISOBASEDIR}/x86_64"
cp "$BUILD/efiboot.img" "$STAGE/boot/efiboot.img"
cp "/boot/EFI/BOOT/BOOTX64.EFI" "$STAGE/EFI/BOOT/BOOTX64.EFI"
mv "$BUILD/airootfs.sfs" "$STAGE/${ARCHISOBASEDIR}/x86_64/airootfs.sfs"

rm -f "$OUT"
# -isohybrid-gpt-basdat sozinho e' um no-op: sem um MBR/GPT real no
# System Area pra "pendurar" a flag, o xorriso nunca escreve tabela de
# particao nenhuma (confirmado: "No System Area was loaded"). Firmware
# UEFI de hardware real normalmente exige uma tabela de particao de
# verdade pra bootar de um pendrive -- por isso usamos
# -append_partition/-appended_part_as_gpt (mesma tecnica do archiso
# real) pra escrever uma GPT de verdade com o efiboot.img como particao
# EFI System de fato.
#
# ACHADO 2026-11-11 (duas sessoes em paralelo, host e notebook):
# apontar o catalogo El Torito pra essa particao anexada via
# '--interval:appended_partition_2:all::' QUEBRA o boot via CD-ROM/VM
# (OVMF: "failed to load Boot0002 ... Not Found"). Causa: esse `--interval`
# nao carrega um tamanho (Ldsiz fica 0 no catalogo) e a particao anexada
# fica bem no fim do volume ISO9660 -- o OVMF infere o tamanho da imagem
# de boot como "fim do volume menos o LBA", que da exatamente 0 ali.
# Reproduzido de forma isolada e controlada (A/B minimal: so' trocando a
# presenca do GPT, tudo mais identico) -- sem GPT bootava via CD-ROM em
# QEMU/OVMF (IDE, AHCI e virtio-SCSI), com GPT sempre falhava nos tres.
# Fix: o catalogo El Torito aponta pro ARQUIVO normal dentro da arvore
# ISO9660 (boot/efiboot.img, que ja e' copiado pra la acima) -- esse tem
# tamanho conhecido via o proprio registro de diretorio ISO9660, entao
# nao depende de inferencia por fim-de-volume. A particao GPT anexada
# continua existindo (duplicando os mesmos bytes do efiboot.img no fim
# do disco) so' para o caso de pendrive/hardware real via USB raw-block.
xorriso -as mkisofs \
  -iso-level 3 \
  -full-iso9660-filenames \
  -volid "$ARCHISOLABEL" \
  -appended_part_as_gpt \
  -append_partition 2 C12A7328-F81F-11D2-BA4B-00A0C93EC93B "$BUILD/efiboot.img" \
  -partition_cyl_align off \
  -eltorito-alt-boot \
  -e boot/efiboot.img \
  -no-emul-boot \
  -isohybrid-gpt-basdat \
  -output "$OUT" \
  "$STAGE"

echo "===ISO OK==="
ls -la "$OUT"
