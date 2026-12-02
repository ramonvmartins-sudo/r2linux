#!/bin/bash
set -euo pipefail

echo "===STEP: fstab==="
cat > /etc/fstab << 'EOF'
# Begin /etc/fstab

# file system   mount-point   type    options            dump  fsck
LABEL=lfsroot    /             ext4    defaults           1     1
LABEL=EFI        /boot         vfat    umask=0077         0     2
LABEL=swap       swap          swap    pri=1              0     0

# End /etc/fstab
EOF
cat /etc/fstab

echo "===STEP: machine-id==="
[ -s /etc/machine-id ] || systemd-machine-id-setup

echo "===STEP: bootctl install==="
bootctl install || bootctl install --no-variables

echo "===STEP: loader.conf==="
mkdir -p /boot/loader/entries
cat > /boot/loader/loader.conf << 'EOF'
default lfs.conf
timeout 3
console-mode max
editor yes
EOF

echo "===STEP: boot entry==="
cat > /boot/loader/entries/lfs.conf << 'EOF'
title   LFS Hibrido
linux   /vmlinuz-6.18.60
options root=LABEL=lfsroot rw
EOF

echo "===STEP: root password==="
echo "root:lfs2026" | chpasswd
echo "Senha de root definida como 'lfs2026' -- trocar apos o primeiro boot."

echo "===STEP: listagem final==="
ls -la /boot /boot/loader/entries
bootctl status || true
