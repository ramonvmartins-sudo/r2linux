#!/bin/bash
set -euo pipefail

echo "===STEP: extract==="
cd /sources
tar -xf linux-6.18.60.tar.xz
cd linux-6.18.60

echo "===STEP: mrproper==="
make mrproper
echo "===STEP: defconfig==="
make defconfig

# --- Mandatory per LFS book chapter 10 (systemd requires these) ---
scripts/config --disable WERROR
scripts/config --enable  PSI
scripts/config --disable PSI_DEFAULT_DISABLED
scripts/config --enable  CGROUPS
scripts/config --enable  MEMCG
scripts/config --enable  RELOCATABLE
scripts/config --enable  RANDOMIZE_BASE
scripts/config --enable  STACKPROTECTOR
scripts/config --enable  STACKPROTECTOR_STRONG
scripts/config --disable UEVENT_HELPER
scripts/config --enable  DEVTMPFS
scripts/config --enable  DEVTMPFS_MOUNT
scripts/config --module  DRM
scripts/config --enable  DRM_FBDEV_EMULATION
scripts/config --enable  FRAMEBUFFER_CONSOLE
scripts/config --enable  X86_X2APIC
scripts/config --enable  PCI
scripts/config --enable  PCI_MSI
scripts/config --enable  IOMMU_SUPPORT
scripts/config --enable  IRQ_REMAP

# --- Storage essentials: this is on an external USB-attached NVMe
#     SSD (RTL9210B bridge -> appears as a USB-SCSI block device),
#     plus the physical machine also has a real internal NVMe and
#     SATA/AHCI. Cover all three paths so the disk is never missed. ---
scripts/config --enable  USB_STORAGE
scripts/config --enable  SCSI
scripts/config --enable  BLK_DEV_SD
scripts/config --enable  BLK_DEV_NVME
scripts/config --enable  SATA_AHCI
scripts/config --enable  USB_XHCI_HCD
scripts/config --enable  EXT4_FS
scripts/config --enable  VFAT_FS
scripts/config --enable  NLS_CODEPAGE_437
scripts/config --enable  NLS_ISO8859_1

# --- Hardware actually detected on this machine (lspci on host):
#     NVIDIA TU106 RTX 2070 (nouveau as in-kernel fallback; the
#     proprietary driver is installed later, out-of-tree, by the
#     GPU driver assistant), Intel I219-V ethernet, Intel AHCI/xHCI. ---
scripts/config --module  DRM_NOUVEAU
scripts/config --module  E1000E
scripts/config --module  SND_HDA_INTEL

# Trim to what this specific machine's running kernel actually uses,
# on top of the explicit selections above (localmodconfig only ADDS
# config needed for currently-loaded modules; it does not clear the
# scripts/config choices already made since olddefconfig below
# re-resolves everything consistently).
echo "===STEP: localmodconfig==="
set +o pipefail
yes "" | make LSMOD=/root/host-lsmod.txt localmodconfig
set -o pipefail

echo "===STEP: olddefconfig==="
make olddefconfig

echo "===STEP: compile==="
make

echo "===STEP: modules_install==="
make modules_install

echo "===STEP: install files==="
KVER=$(make -s kernelrelease)
cp -v arch/x86/boot/bzImage /boot/vmlinuz-${KVER}
cp -v System.map /boot/System.map-${KVER}
cp -v .config /boot/config-${KVER}
echo "KERNEL_VERSION=${KVER}" > /root/kernel-version.env

echo "Kernel ${KVER} instalado em /boot"
