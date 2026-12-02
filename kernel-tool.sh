#!/bin/bash
# kernel-tool: auto-detect-and-build, or manual menuconfig, for the
# currently installed kernel source in /usr/src/linux.
#
# Usage (run as root, inside this system):
#   kernel-tool auto      - detect hardware (lsmod) + rebuild + install
#   kernel-tool menuconfig - open the ncurses config editor manually,
#                            then build + install whatever you saved
set -euo pipefail

cd /usr/src/linux

case "${1:-auto}" in
  auto)
    make olddefconfig
    make LSMOD=<(lsmod) localmodconfig </dev/null || true
    make olddefconfig
    ;;
  menuconfig)
    make menuconfig
    ;;
  *)
    echo "Uso: kernel-tool [auto|menuconfig]" >&2
    exit 1
    ;;
esac

make
make modules_install
KVER=$(make -s kernelrelease)
cp -v arch/x86/boot/bzImage /boot/vmlinuz-${KVER}
cp -v System.map /boot/System.map-${KVER}
cp -v .config /boot/config-${KVER}
echo "Kernel ${KVER} instalado. Rode 'bootctl update' ou recrie a entrada do systemd-boot se o nome mudou."
