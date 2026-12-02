#!/bin/bash
# 60-slim-iso.sh: emagrece a arvore da ISO antes do 59-build-live-iso.sh.
# Roda no HOST, como root. Pode rodar de novo (idempotente).
#
# Sai da ISO (e do sistema instalado a partir dela):
#  - driver NVIDIA (nvidia-open-dkms, nvidia-utils e as libs EGL que so ele
#    usa): o driver-assistant instala depois, na maquina que tiver NVIDIA.
#    Na sessao live, placa NVIDIA fica com o nouveau.
#  - documentacao (doc, gtk-doc, man, info, help do GNOME) e idiomas, menos
#    portugues e ingles. O NoExtract no pacman.conf impede que voltem nas
#    atualizacoes.
#  - a senha do root da arvore (o instalador pede uma nova); a chave do
#    pacman e gerada no boot pelo r2-pacman-init.service.
# A arvore do Gentoo nao sai daqui: o 59 so a exclui do squashfs, e o
# Surface baixa na primeira vez que precisar (ensure_gentoo_tree).
set -euo pipefail

T=${T:-/home/ramon/r2linux-vm/iso-rebuild/root}
BK=${BK:-/home/ramon/r2linux-vm/backup-slim-$(date +%Y%m%d)}
KEEP_LOCALE='^(pt|pt_BR|pt_PT|en|en_US|en_GB|locale\.alias)$'
KEEP_HELP='^(C|pt|pt_BR)$'

[ "$(id -u)" = 0 ] || { echo "rode como root"; exit 1; }
[ -d "$T/usr/share" ] || { echo "arvore nao encontrada: $T"; exit 1; }

echo "== [1/4] backup do que sai fora do pacman ($BK) =="
mkdir -p "$BK"
if [ ! -s "$BK/docs-locale.tar.zst" ]; then
  tar -C "$T" --zstd -cf "$BK/docs-locale.tar.zst" \
    usr/share/doc usr/share/gtk-doc usr/share/man usr/share/info \
    usr/share/help usr/share/locale
fi
ls -la "$BK"

echo "== [2/4] pacotes =="
rm_pkgs=()
for p in nvidia-open-dkms nvidia-utils gnome-user-docs; do
  arch-chroot "$T" pacman -Q "$p" >/dev/null 2>&1 && rm_pkgs+=("$p")
done
if [ ${#rm_pkgs[@]} -gt 0 ]; then
  arch-chroot "$T" pacman -Rns --noconfirm "${rm_pkgs[@]}"
else
  echo "nada a remover"
fi

echo "== [3/4] NoExtract no pacman.conf =="
if ! grep -q "R2 Linux: sem documentacao" "$T/etc/pacman.conf"; then
  sed -i '/^#NoExtract/a\
# R2 Linux: sem documentacao e so portugues/ingles (60-slim-iso.sh)\
NoExtract = usr/share/doc/* usr/share/gtk-doc/* usr/share/man/* usr/share/info/*\
NoExtract = usr/share/help/* !usr/share/help/C/* !usr/share/help/pt/* !usr/share/help/pt_BR/*\
NoExtract = usr/share/locale/* !usr/share/locale/pt/* !usr/share/locale/pt_BR/* !usr/share/locale/pt_PT/* !usr/share/locale/en/* !usr/share/locale/en_US/* !usr/share/locale/en_GB/* !usr/share/locale/locale.alias' "$T/etc/pacman.conf"
fi
grep -n "^NoExtract" "$T/etc/pacman.conf"

echo "== [4/4] apagando documentacao e idiomas =="
before=$(du -sxm "$T/usr" | cut -f1)
find "$T/usr/share/doc" "$T/usr/share/gtk-doc" "$T/usr/share/man" "$T/usr/share/info" \
  -mindepth 1 -maxdepth 1 -exec rm -rf {} +
for d in "$T"/usr/share/locale/*; do
  [[ $(basename "$d") =~ $KEEP_LOCALE ]] || rm -rf "$d"
done
for d in "$T"/usr/share/help/*; do
  [[ $(basename "$d") =~ $KEEP_HELP ]] || rm -rf "$d"
done
after=$(du -sxm "$T/usr" | cut -f1)
echo "usr: ${before}M -> ${after}M"
echo "== extra: root sem senha na ISO, servico da chave do pacman =="
usermod -R "$T" -p '!' root
install -Dm644 "$(dirname "$0")/r2-pacman-init.service" "$T/etc/systemd/system/r2-pacman-init.service"
arch-chroot "$T" systemctl enable r2-pacman-init.service
echo FIM_SLIM
