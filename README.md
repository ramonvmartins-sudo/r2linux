<p align="center">
  <img src="docs/imagens/logo.png" alt="R2 Linux" width="520">
</p>

<p align="center">
  <b>Arch Linux por baixo, Gentoo do lado, um gerenciador de pacotes só pra tudo.</b><br>
  GNOME · instalador próprio · binário quando existe, compilação da fonte quando não existe
</p>

<p align="center">
  <a href="https://github.com/ramonvmartins-sudo/r2linux/releases/latest/download/r2linux-live-amd64.iso"><b>⬇ Baixar a ISO (2,1 GB)</b></a>
  ·
  <a href="https://github.com/ramonvmartins-sudo/r2linux/releases/latest">Notas da versão e SHA-256</a>
  ·
  <a href="#como-ajudar">Como ajudar</a>
</p>

---

## O que é

O R2 Linux é uma distribuição baseada no **Arch Linux**. A base vem de um `pacstrap` do Arch, com o `pacman`, os repositórios oficiais e o kernel do Arch, uns 850 pacotes. O R2 acrescenta três coisas:

- **Surface**: um gerenciador de pacotes que procura nos repositórios oficiais do Arch, no AUR e na árvore oficial do **Gentoo**, e instala pelo caminho certo: `pacman` para binários e `emerge` para o que precisa ser compilado.
- **Excalibur**: instalador próprio, com interface gráfica e de terminal.
- **Identidade e ajustes**: logo, papel de parede, tela de login, assistentes de hardware e de driver, e sincronização do kernel quando a partição EFI é dividida com outro sistema.

### Não é Linux From Scratch

O projeto começou como um LFS/BLFS compilado à mão, e os scripts `01-…` a `58-…` deste repositório são dessa fase. Eles ficam aqui como histórico, mas **não montam o R2 atual**. Desde novembro de 2026 a base é Arch: o sistema base vem de pacotes do Arch e é atualizado com `pacman -Syu`, sem ninguém recompilar o glibc à mão.

O que sobreviveu da fase LFS foi a ideia: ter binário pronto e compilação da fonte no mesmo sistema, sem que um atrapalhe o outro. É isso que o Surface faz.

<p align="center">
  <img src="docs/imagens/desktop.png" alt="Sessão live do R2 Linux" width="800"><br>
  <sub>Sessão live, logo depois do boot.</sub>
</p>

## Surface

Um comando para três fontes de software:

| Fonte | Como instala | Quando é usada |
|---|---|---|
| Repositórios oficiais do Arch (`core`, `extra`) | `pacman -S`, binário pronto | Sempre que o pacote existe lá. É a primeira opção. |
| AUR | clona o PKGBUILD, `makepkg`, `pacman -U` | Quando não está nos oficiais, ou com `aur:nome`. |
| Árvore oficial do Gentoo | `emerge` do ebuild, compilado na máquina | Quando não está nos oficiais, ou com `categoria/nome`. |

```console
$ surface search syncthing        # procura nas três fontes
$ sudo surface install syncthing  # nome exato: oficial → AUR / Gentoo
$ sudo surface install aur:neofetch-git
$ sudo surface install net-p2p/syncthing
$ sudo surface update             # atualiza o que o Surface instalou
$ sudo surface remove htop        # remove pelo backend certo
$ sudo surface purge htop         # remove + dependências órfãs
$ sudo surface clean              # limpa cache e resto de compilação
$ surface status
```

Antes de instalar qualquer coisa, o Surface:

1. **Checa a máscara** (`/etc/surface/package.mask`). Pacotes críticos da base, como `glibc`, `gcc`, `systemd`, `linux` e `pacman`, ficam bloqueados: esses só mudam pelo `pacman -Syu`.
2. **Resolve as dependências** do PKGBUILD ou do ebuild. O que já está instalado, por qualquer um dos dois lados, numa versão que serve, não é baixado de novo.
3. **Checa conflito de arquivos**: se o pacote novo for sobrescrever arquivo de outro pacote, ele para sem tocar em nada.
4. **Registra** em `/var/lib/surface/registry.json` qual backend instalou cada pacote. O `pacman` e o Portage nunca disputam o mesmo pacote.

Quando o nome existe no AUR **e** no Gentoo, o Surface não escolhe por você: pede `aur:nome` ou `categoria/nome`. O GitHub não é usado como fonte de propósito: não existe um índice confiável de "como compilar isso", e instalar a partir de uma busca genérica seria rodar código que ninguém revisou.

A árvore do Gentoo (cerca de 600 MB) não vem na ISO. O Surface baixa na primeira vez que precisar dela.

<p align="center">
  <img src="docs/imagens/surface.png" alt="Surface, interface gráfica" width="560"><br>
  <sub>A interface gráfica do Surface. Ela só chama o comando <code>surface</code> e mostra a saída.</sub>
</p>

## Excalibur, o instalador

- Particionamento automático (disco inteiro) ou guiado (usa espaço livre e mantém o que já existe).
- **LUKS2** opcional na raiz e no `/home`.
- **Dual boot**: pode usar uma partição EFI já existente sem reinstalar o bootloader do outro sistema. O kernel do R2 vai para `EFI/r2linux/`.
- Pode **reaproveitar um `/home` existente** e o usuário dono dele, sem apagar os dados.
- `ext4` (padrão), `ext3` ou `ext2`; swapfile calculado pela RAM.
- Senhas ficam só na memória, nunca em disco ou log.

<p align="center">
  <img src="docs/imagens/instalador.png" alt="Instalador do R2 Linux" width="560">
</p>

## Baixar e testar

1. Baixe a [ISO](https://github.com/ramonvmartins-sudo/r2linux/releases/latest/download/r2linux-live-amd64.iso) e o [`.sha256`](https://github.com/ramonvmartins-sudo/r2linux/releases/latest/download/r2linux-live-amd64.iso.sha256), e confira: `sha256sum -c r2linux-live-amd64.iso.sha256`.
2. Grave num pendrive (`dd`, Ventoy, Fedora Media Writer…) ou rode numa VM.
3. Ligue em modo **UEFI** (não há boot por BIOS legado). Desative o Secure Boot.
4. Na sessão live, abra **Instalador do R2 Linux**.

Para testar numa VM com QEMU:

```console
$ qemu-system-x86_64 -enable-kvm -m 4G -machine q35 \
    -bios /usr/share/edk2/x64/OVMF.4m.fd \
    -cdrom r2linux-live-amd64.iso
```

**O que já sabemos:**

- Placa NVIDIA fica com o `nouveau` na sessão live. Depois de instalar, rode `sudo driver-assistant` para instalar o driver oficial.
- A ISO só traz português e inglês, e não traz documentação (`man`, `doc`, ajuda do GNOME), para ficar menor.
- Na primeira vez que liga, o sistema gera a própria chave do `pacman`, o que leva alguns segundos.

## Como ajudar

O R2 Linux é um projeto de uma pessoa só, e ainda é jovem. **Teste, quebre e conte o que aconteceu.**

- **Testou numa máquina de verdade?** Abra uma [issue](https://github.com/ramonvmartins-sudo/r2linux/issues) dizendo o hardware e o que funcionou ou não. Relato de "funcionou" também ajuda.
- **Achou um bug?** Diga o que fez, o que esperava e o que aconteceu. Para o Surface, mande a saída do comando. Para o instalador, mande o log que aparece na tela de progresso.
- **Quer mexer no código?** Pull requests são bem-vindos, principalmente para:
  - suporte a `btrfs` e `xfs` no Excalibur;
  - o resolvedor de dependências de ebuild do Surface, que hoje ignora condicionais de USE (`foo? ( bar )`) e grupos `|| ( a b )`;
  - tradução da interface (hoje só em português);
  - boot por BIOS legado.
- **Ideias e dúvidas**: abra uma issue também.

## Organização do repositório

| Arquivo | O que é |
|---|---|
| `surface.py` / `surface-gui` | Surface (comando e interface GTK4/libadwaita). |
| `excalibur` / `excalibur-gui` | Instalador (bash e interface GTK4, que conduz o bash por um pty). |
| `60-slim-iso.sh` | Emagrece a árvore antes da ISO: tira o driver NVIDIA, documentação, idiomas extras e a senha do root. |
| `59-build-live-iso.sh` | Gera a ISO live (initramfs `r2live`, squashfs zstd, systemd-boot). Deixa de fora a árvore do Gentoo, a chave do pacman e o `machine-id`. |
| `r2-pacman-init.service` | Gera a chave do `pacman` no primeiro boot. |
| `driver-assistant.sh` | Detecta a GPU e instala o driver (NVIDIA via `nvidia-open-dkms`, com `linux-headers` da mesma versão do kernel). |
| `hw-assistant.sh` | Levantamento de hardware e firmware faltando (`scan` / `fix`). |
| `r2-sync-kernel`, `*.hook` | Mantêm a cópia do kernel em `EFI/r2linux` em dia quando a partição EFI é dividida com outro sistema. |
| `mkinitcpio-r2live.conf`, `r2live.preset`, `49-r2linux-live.rules` | Configuração da sessão live. |
| `portage-fix/PKGBUILD` | Portage empacotado para o `pacman`, com patch de `EPREFIX` vazio. |
| `apply-r2-logo.sh`, `apply-surface-fix.sh` | Correções para sistemas já instalados. |
| `01-…` a `58-…`, `wrap-base-packages.py`, `calamares-config/` | **Histórico** da fase LFS e do Calamares (trocado pelo Excalibur). Não são usados na base atual. |

Os scripts têm caminhos fixos do ambiente onde foram escritos (`/home/ramon/...`). Ajuste antes de rodar.

## Licença

[GPLv3](LICENSE).
