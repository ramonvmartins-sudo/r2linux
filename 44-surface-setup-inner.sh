#!/bin/bash
# Registro de referencia da instalacao do "surface", o gerenciador de
# pacotes hibrido do R2 Linux (substitui o pkg-wrapper anterior). Os
# passos abaixo ja foram aplicados ao sistema ao vivo durante o
# desenvolvimento (validados com pacotes de teste reais: surf-hello,
# surf-world, surf-needsnew, surf-any, surf-greet, surf-brew, surf-clash
# -- todos desinstalados depois do teste). Este script documenta o que
# foi feito; nao precisa ser re-executado no sistema atual.
set -e

echo "===removendo pkg-wrapper (substituido pelo surface)==="
rm -f /usr/local/sbin/pkg-wrapper
rm -rf /var/lib/pkg-wrapper

echo "===instalando surface==="
install -Dm755 /root/surface.py /usr/local/sbin/surface
mkdir -pv /var/lib/surface /etc/surface

echo "===SETUP DO SURFACE CONCLUIDO==="
echo "Uso: surface install-pacman <dir-com-PKGBUILD> [--skip-resolve]"
echo "     surface install-emerge <caminho/para/pacote-versao.ebuild> [--skip-resolve]"
echo "     surface resolve <PKGBUILD-ou-ebuild>"
echo "     surface status [pacote]"
echo "     surface mask <pacote> <motivo | conflito:x,y,z>"
echo "     surface unmask <pacote>"
