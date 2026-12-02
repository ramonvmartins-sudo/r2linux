#!/bin/bash
set -e

mkdir -p /iso-stage
rm -f /iso-stage/system.squashfs

mksquashfs / /iso-stage/system.squashfs \
  -comp xz -b 1M \
  -wildcards \
  -e proc sys dev run tmp sources "var/tmp" \
  -e "boot/EFI" "boot/loader" "boot/initramfs-live.img" \
  -e iso-stage \
  -noappend

echo "===SQUASHFS OK==="
ls -la /iso-stage/system.squashfs
unsquashfs -l /iso-stage/system.squashfs | wc -l
