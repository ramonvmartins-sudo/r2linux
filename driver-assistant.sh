#!/bin/bash
# driver-assistant: detecta hardware de GPU e instala o driver apropriado.
#
# NVIDIA: instala o pacote oficial do Arch (nvidia-open-dkms + nvidia-utils)
# via Surface -- muito mais simples e seguro que compilar o .run manualmente
# contra o kernel (abordagem antiga, usada so quando a base era LFS puro).
# O DKMS monta o modulo com o linux-headers, que tem que ser da MESMA versao
# do kernel instalado -- ver match_headers().
#
# AMD/Intel: os drivers (amdgpu/i915) ja vem no kernel; so confirma
# que o modulo esta disponivel. A pilha de espaco de usuario (mesa)
# e instalada na fase do ambiente grafico (GNOME).
set -uo pipefail

SURFACE="/usr/local/sbin/surface"

detect_gpu() {
  lspci -nn | grep -iE "vga|3d controller" || true
}

pkg_version() { pacman -Q "$1" 2>/dev/null | awk '{print $2}'; }

# Pasta de modulos que pertence ao pacote "linux" instalado (nao usa so o
# "uname -r": dentro de um chroot ele mostra o kernel do outro sistema).
kernel_release() {
  local f
  for f in /usr/lib/modules/*/pkgbase; do
    if [ -f "$f" ] && [ "$(cat "$f")" = "linux" ]; then
      basename "$(dirname "$f")"
      return 0
    fi
  done
  return 1
}

module_version() { modinfo -k "$1" -F version nvidia 2>/dev/null; }

fail() { echo "ERRO: $*" >&2; exit 1; }

# linux-headers PRECISA ser da mesma versao do kernel. Se for mais novo, o
# hook do DKMS apaga o driver que funcionava e nao consegue montar o novo
# (aconteceu em 2026-11-14: o R2 ficou sem driver e com resolucao baixa).
# O kernel nao e atualizado aqui: o boot usa uma copia dele na particao EFI.
match_headers() {
  local kver="$1" repo
  if [ "$(pkg_version linux-headers)" = "$kver" ]; then
    echo "== linux-headers ja e da versao do kernel ($kver) =="
    return 0
  fi
  echo "== Instalando linux-headers $kver (mesma versao do kernel) =="
  repo=$(LC_ALL=C pacman -Si linux-headers 2>/dev/null | awk '/^Version/ {print $3; exit}')
  if [ "$repo" = "$kver" ]; then
    "$SURFACE" install linux-headers || return 1
  else
    # versao antiga: arquivo oficial do Arch (o pacman confere a assinatura)
    pacman -U --noconfirm \
      "https://archive.archlinux.org/packages/l/linux-headers/linux-headers-${kver}-x86_64.pkg.tar.zst" || return 1
  fi
  [ "$(pkg_version linux-headers)" = "$kver" ]
}

install_nvidia() {
  echo "== GPU NVIDIA detectada =="
  [ "$(id -u)" -eq 0 ] || fail "rode com sudo."
  [ ! -e /var/lib/pacman/db.lck ] || fail "o pacman esta travado (/var/lib/pacman/db.lck). Outra instalacao pode estar em andamento. Nada foi mudado."

  local kver krel drv
  kver=$(pkg_version linux)
  [ -n "$kver" ] || fail "nao achei o pacote 'linux'. Nada foi mudado."
  krel=$(kernel_release) || fail "nao achei os modulos do kernel linux. Nada foi mudado."
  if ! systemd-detect-virt --quiet --chroot && [ "$(uname -r)" != "$krel" ]; then
    fail "o kernel em uso ($(uname -r)) nao e o instalado ($krel). Nada foi mudado."
  fi

  match_headers "$kver" || fail "nao consegui deixar o linux-headers na versao $kver. Parei antes de mexer no driver."

  command -v dkms >/dev/null || "$SURFACE" install dkms || fail "nao consegui instalar o dkms."
  # so instala o que falta: reinstalar apagaria um driver que ja funciona
  [ -n "$(pkg_version nvidia-open-dkms)" ] || "$SURFACE" install nvidia-open-dkms || fail "nao consegui instalar o nvidia-open-dkms."
  [ -n "$(pkg_version nvidia-utils)" ] || "$SURFACE" install nvidia-utils || fail "nao consegui instalar o nvidia-utils."

  drv=$(pkg_version nvidia-open-dkms); drv=${drv%-*}
  if [ "$(module_version "$krel")" != "$drv" ]; then
    echo "== Montando o driver $drv para o kernel $krel =="
    dkms install "nvidia/$drv" -k "$krel" || fail "o driver nao foi montado. Veja /var/lib/dkms/nvidia/$drv/build/make.log"
    depmod "$krel"
  fi

  cat > /etc/modprobe.d/nvidia.conf << 'EOC'
options nvidia-drm modeset=1
blacklist nouveau
EOC

  # so diz que deu certo depois de conferir
  [ "$(module_version "$krel")" = "$drv" ] || fail "o driver $drv nao apareceu para o kernel $krel."
  [ "$(pkg_version nvidia-utils | sed 's/-[^-]*$//')" = "$drv" ] || fail "nvidia-utils e o driver ($drv) sao de versoes diferentes."
  echo "== OK: driver NVIDIA $drv pronto para o kernel $krel. Se acabou de ser montado, reinicie para usar. =="
}

check_amd() {
  echo "== GPU AMD detectada. Driver amdgpu ja incluso no kernel. =="
  echo "   Mesa/userspace sera instalado na fase do ambiente grafico."
}

check_intel() {
  echo "== GPU Intel detectada. Driver i915 ja incluso no kernel. =="
  echo "   Mesa/userspace sera instalado na fase do ambiente grafico."
}

main() {
  local gpus
  gpus=$(detect_gpu)
  echo "Hardware de GPU detectado:"
  echo "$gpus"
  echo

  # pelo codigo do fabricante: procurar "ati" no texto achava "CorporATIon"
  if echo "$gpus" | grep -qi "\[10de:"; then
    install_nvidia
  fi
  if echo "$gpus" | grep -qi "\[1002:"; then
    check_amd
  fi
  if echo "$gpus" | grep -qi "\[8086:"; then
    check_intel
  fi
}

main "$@"
