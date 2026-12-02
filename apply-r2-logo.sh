#!/bin/bash
# Coloca o logo ASCII do R2 Linux no fastfetch, no lugar do logo generico
# do Arch (que aparecia por causa do ID_LIKE=arch no /etc/os-release --
# nao existe entrada "R2 Linux" no banco de logos embutido do fastfetch).
#
# Usa um logo em ASCII art de verdade (nao uma imagem) porque a
# renderizacao de imagem do fastfetch (chafa/sixel/kitty) nao funcionou
# de forma confiavel no ambiente de teste -- ASCII e o mesmo mecanismo
# que TODOS os logos nativos do fastfetch usam, entao funciona garantido
# em qualquer terminal.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "roda como root (sudo bash <este-script>)" >&2; exit 1; }

mkdir -p /etc/fastfetch

cat > /etc/fastfetch/r2-logo.txt << 'R2_LOGO_EOF'

[1;31m█[1;34m█████     ██████ [0m
[1;34m█     █   █      █[0m
[1;34m█     █          █[0m
[1;34m█     █         █ [0m
[1;34m██████         █  [0m
[1;34m█   █         █   [0m
[1;34m█    █       █    [0m
[1;34m█     █     █     [0m
[1;34m█     █   ████████[0m

      [1;34mR2 [1;37mLINUX[0m

R2_LOGO_EOF

cat > /etc/fastfetch/config.jsonc << 'R2_CONFIG_EOF'
{
  "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
  "logo": {
    "type": "file-raw",
    "source": "/etc/fastfetch/r2-logo.txt"
  },
  "modules": [
    "title",
    "separator",
    "os",
    "host",
    "kernel",
    "uptime",
    "packages",
    "shell",
    "display",
    "de",
    "wm",
    "wmtheme",
    "theme",
    "icons",
    "font",
    "cursor",
    "terminal",
    "termfont",
    "cpu",
    "gpu",
    "memory",
    "swap",
    "disk",
    "localip",
    "locale",
    "break",
    "colors"
  ]
}
R2_CONFIG_EOF

echo "OK: logo do R2 Linux configurado. Rode 'fastfetch' pra ver."
