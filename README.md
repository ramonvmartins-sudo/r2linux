# R2 Linux

Distribuição Linux híbrida: base construída à mão no estilo Linux From Scratch / BLFS, com o `pacman` do Arch (binários, AUR) e o Portage do Gentoo (compilação da fonte) lado a lado, desktop GNOME e ISO live instalável.

## Componentes

| Arquivo | O que é |
|---|---|
| `01-…` a `58-…` | Scripts da construção, na ordem em que rodaram. `*-inner.sh` roda dentro do chroot; o par sem `-inner` monta o chroot e chama o de dentro. |
| `60-slim-iso.sh` | Emagrece a árvore antes da ISO: tira o driver NVIDIA (instalado depois pelo `driver-assistant`), documentação e idiomas além de português e inglês. Roda antes do 59. |
| `59-build-live-iso.sh` | Gera a ISO live (initramfs `r2live`, squashfs zstd, imagem EFI com systemd-boot). Sem a árvore do Gentoo: o Surface baixa no primeiro uso. |
| `surface.py` / `surface-gui` | **Surface**: gerenciador de pacotes que unifica `pacman`/AUR e `emerge`, com busca, máscara (`/etc/surface/package.mask`) e registro próprio. |
| `excalibur` / `excalibur-gui` | **Excalibur**: instalador (terminal e GTK4). Particionamento, LUKS opcional e reaproveitamento de `/home` e usuário existentes. |
| `hw-assistant.sh` | Levantamento de hardware e firmware faltando (`scan` / `fix`). |
| `driver-assistant.sh` | Instalação de drivers (ex.: NVIDIA) depois de instalar. |
| `r2-sync-kernel`, `*.hook` | Hooks do pacman que mantêm em dia a cópia do kernel em `EFI/r2linux` quando a ESP é dividida com outro sistema. |
| `mkinitcpio-r2live.conf`, `r2live.preset`, `49-r2linux-live.rules` | Configuração da sessão live. |
| `wrap-base-packages.py` | Registra no pacman (`--dbonly`) os pacotes da base construídos à mão, para o Surface rastrear versões. |
| `portage-fix/PKGBUILD` | Portage empacotado para o pacman, com patch de `EPREFIX` vazio. |
| `apply-r2-logo.sh` | Logo ASCII do R2 no fastfetch. |
| `apply-surface-fix.sh` | Atualiza o Surface num sistema já instalado (versão antiga embutida). |
| `calamares-config/` | Configuração do Calamares (abandonado em favor do Excalibur; mantido como referência). |

## Observações

- Os scripts têm caminhos fixos do ambiente onde foram escritos (`/home/ramon/...`, `/mnt/lfs`). Ajuste antes de rodar.
- `02-prepare-env.sh` e `boot-setup-inner.sh` definem senhas **provisórias de construção** (`lfs`, `lfs2026`). O instalador pede senhas novas; não reaproveite essas.
- O `jhalfs` usado na construção é do projeto LFS e não está incluído: <https://www.linuxfromscratch.org/alfs/>.

## Licença

GPLv3. Veja [LICENSE](LICENSE).
