#!/bin/bash
set -e

STAGE=/tmp/initramfs-live-build
rm -rf "$STAGE"
mkdir -p "$STAGE"/{proc,sys,dev,run,mnt,lib64,usr/bin,usr/sbin,usr/lib}

# merged-usr identico ao sistema real: /bin,/lib,/sbin sao symlinks
# pra usr/*; /lib64 e diretorio real com symlinks relativos pro
# dynamic linker -- sem isso a cadeia do interpretador ELF quebra.
ln -sf usr/bin "$STAGE/bin"
ln -sf usr/lib "$STAGE/lib"
ln -sf usr/sbin "$STAGE/sbin"

copy_bin() {
  # -L desreferencia symlinks (libfoo.so.N -> libfoo.so.N.M real) --
  # copia sempre o conteudo de verdade, nunca so o link, senao o
  # initramfs fica com links quebrados apontando pro arquivo real
  # que nunca foi copiado.
  local bin="$1"
  local dest="$STAGE$bin"
  [ -e "$dest" ] && return 0
  mkdir -p "$(dirname "$dest")"
  cp -aL "$bin" "$dest"
  ldd "$bin" 2>/dev/null | grep -oE '/[^ ]+' | while read -r lib; do
    [ -e "$lib" ] || continue
    libdest="$STAGE$lib"
    [ -e "$libdest" ] && continue
    mkdir -p "$(dirname "$libdest")"
    cp -aL "$lib" "$libdest"
  done
}

for b in /usr/bin/bash /usr/bin/mount /usr/bin/umount /usr/bin/mkdir \
         /usr/bin/mknod /usr/sbin/modprobe /usr/sbin/blkid \
         /usr/sbin/switch_root /usr/bin/cat /usr/bin/sleep /usr/bin/sh \
         /usr/bin/ln /usr/bin/mkdir; do
  copy_bin "$b"
done

# ld.so.cache -- sem isso a resolucao de libs fica lenta/pode falhar.
# O ld-linux-x86-64.so.2 em si ja e coberto pelo copy_bin (aparece no
# ldd de cada binario), sempre dereferenciado (-L), entao nao precisa
# de tratamento especial separado aqui.
mkdir -p "$STAGE/etc"
cp -aL /etc/ld.so.cache "$STAGE/etc/" 2>/dev/null || true

cat > "$STAGE/init" << 'INITEOF'
#!/bin/bash
# init do ambiente live do R2 Linux -- monta o squashfs do sistema +
# overlay gravavel em tmpfs, troca a raiz e entrega o controle pro
# systemd normal (o mesmo usado no sistema instalado).
set -e

export PATH=/usr/sbin:/usr/bin:/sbin:/bin

mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
mount -t tmpfs -o mode=0755 tmpfs /run 2>/dev/null || true
# /dev ja vem montado via devtmpfs automatico do kernel (CONFIG_DEVTMPFS_MOUNT=y)

mkdir -p /run/r2linux-live/medium
mkdir -p /run/r2linux-live/lower
mkdir -p /run/r2linux-live/overlay
mkdir -p /run/r2linux-live/newroot

echo "r2linux-live: procurando midia (label R2LINUXLIVE)..."
DEV=""
for i in $(seq 1 60); do
  DEV=$(blkid -L R2LINUXLIVE 2>/dev/null) && [ -n "$DEV" ] && break
  sleep 0.5
done

if [ -z "$DEV" ]; then
  echo "r2linux-live: midia nao encontrada apos 30s. Abrindo shell de emergencia."
  exec /usr/bin/bash
fi

echo "r2linux-live: midia encontrada em $DEV, montando..."
mount -t iso9660 -o ro "$DEV" /run/r2linux-live/medium

mount -t squashfs -o ro,loop /run/r2linux-live/medium/system.squashfs /run/r2linux-live/lower

mount -t tmpfs tmpfs /run/r2linux-live/overlay
mkdir -p /run/r2linux-live/overlay/upper /run/r2linux-live/overlay/work

mount -t overlay overlay \
  -o lowerdir=/run/r2linux-live/lower,upperdir=/run/r2linux-live/overlay/upper,workdir=/run/r2linux-live/overlay/work \
  /run/r2linux-live/newroot

# mantem o squashfs original acessivel dentro da nova raiz, no caminho
# que o unpackfs.conf do Calamares espera (pra instalar sem rebaixar
# a rede nem recomprimir nada -- so copia o mesmo squashfs pro disco).
mkdir -p /run/r2linux-live/newroot/run/r2linux-live/squashfs
mount --bind /run/r2linux-live/medium /run/r2linux-live/newroot/run/r2linux-live/squashfs

echo "r2linux-live: trocando raiz..."
exec switch_root /run/r2linux-live/newroot /usr/lib/systemd/systemd
INITEOF
chmod +x "$STAGE/init"

ln -sf /init "$STAGE/sbin/init" 2>/dev/null || true

cd "$STAGE"
find . | cpio -o -H newc 2>/dev/null | gzip -9 > /boot/initramfs-live.img

echo "===INITRAMFS LIVE OK==="
ls -la /boot/initramfs-live.img
