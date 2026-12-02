#!/bin/bash
set -uo pipefail
LFS=/mnt/lfs

cleanup() {
  mountpoint -q $LFS/dev/pts && umount -v $LFS/dev/pts
  mountpoint -q $LFS/dev && umount -v $LFS/dev
  mountpoint -q $LFS/run && umount -v $LFS/run
  mountpoint -q $LFS/proc && umount -v $LFS/proc
  mountpoint -q $LFS/sys && umount -v $LFS/sys
}
trap cleanup EXIT

mountpoint -q $LFS/dev || mount -v --bind /dev $LFS/dev
mountpoint -q $LFS/dev/pts || mount -vt devpts devpts -o gid=5,mode=0620 $LFS/dev/pts
mountpoint -q $LFS/proc || mount -vt proc proc $LFS/proc
mountpoint -q $LFS/sys || mount -vt sysfs sysfs $LFS/sys
mountpoint -q $LFS/run || mount -vt tmpfs tmpfs $LFS/run

cp /etc/resolv.conf $LFS/etc/resolv.conf
cp /home/ramon/lfs-build/36-networkmanager-gi-rebuild-inner.sh $LFS/root/36-networkmanager-gi-rebuild-inner.sh
chmod +x $LFS/root/36-networkmanager-gi-rebuild-inner.sh

/usr/bin/chroot $LFS /usr/bin/env -i HOME=/root TERM="$TERM" \
  PATH=/usr/bin:/usr/sbin MAKEFLAGS="-j$(nproc)" \
  /bin/bash --login /root/36-networkmanager-gi-rebuild-inner.sh
INNER_EXIT=$?
echo "INNER_SCRIPT_EXIT=${INNER_EXIT}"
exit "${INNER_EXIT}"
