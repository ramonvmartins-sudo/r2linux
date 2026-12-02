#!/bin/bash
set -e
cd /sources
rm -rf systemd-256.4
tar -xf systemd-256.4.tar.gz
cd systemd-256.4

sed -i -e 's/GROUP="render"/GROUP="video"/' \
       -e 's/GROUP="sgx", //' rules.d/50-udev-default.rules.in
mkdir -p build
cd build

meson setup ..                \
      --prefix=/usr           \
      --buildtype=release     \
      -D default-dnssec=no    \
      -D firstboot=false      \
      -D install-tests=false  \
      -D ldconfig=false       \
      -D sysusers=false       \
      -D rpmmacrosdir=no      \
      -D homed=disabled       \
      -D userdb=false         \
      -D man=disabled         \
      -D mode=release         \
      -D pamconfdir=no        \
      -D dev-kvm-mode=0660    \
      -D nobody-group=nogroup \
      -D sysupdate=disabled   \
      -D ukify=disabled       \
      -D efi=true             \
      -D bootloader=enabled   \
      -D sbat-distro=lfshibrido          \
      -D sbat-distro-summary=LFS-Hibrido \
      -D sbat-distro-pkgname=systemd     \
      -D sbat-distro-version=256.4       \
      -D sbat-distro-url=https://www.linuxfromscratch.org \
      -D docdir=/usr/share/doc/systemd-256.4
ninja
ninja install

cd /sources
rm -rf systemd-256.4
echo "systemd reconstruido com suporte a EFI/sd-boot"
ls -la /usr/lib/systemd/boot/efi/
