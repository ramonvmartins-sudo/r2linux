#!/bin/bash
# hw-assistant: deteccao automatica de hardware (alem de GPU) e resolucao
# automatica de driver/firmware faltando.
#
# Camadas:
#   1. Deteccao: varre PCI (lspci -nnk) e USB (lsusb -t) por vendor:device.
#   2. Diagnostico: dispositivo sem "Kernel driver in use" numa classe que
#      normalmente precisa de driver = driver faltando; dmesg com
#      "firmware: failed to load X" / "Direct firmware load for X failed"
#      = firmware faltando mesmo com driver carregado.
#   3. Resolucao:
#        - firmware faltando -> baixa o blob especifico do mirror oficial
#          do linux-firmware (https://anduin.linuxfromscratch.org/BLFS/linux-firmware/)
#          e recarrega via udevadm trigger.
#        - driver nao compilado no kernel -> aponta para o kernel-tool.
#        - GPU com driver proprietario (NVIDIA) -> delega para o driver-assistant.
#   4. Relatorio terso: uma linha por item, sem ruido.
set -uo pipefail

FIRMWARE_MIRROR="https://anduin.linuxfromscratch.org/BLFS/linux-firmware"
FIRMWARE_DIR="/usr/lib/firmware"

# Classes PCI que normalmente exigem um driver de kernel para funcionar.
# (bridges, host controllers genericos, SMBus, etc. sao ignorados de proposito --
# nao precisam de driver dedicado e gerariam falso-positivo.)
RELEVANT_PCI_CLASS='Ethernet|Network controller|VGA compatible controller|3D controller|Display controller|Audio device|Multimedia audio controller|SATA controller|USB controller|RAID bus controller|Wireless|Bluetooth|NVMe'

pci_report() {
  local block="" desc="" has_driver=0 found=0
  while IFS= read -r line; do
    if [[ "$line" =~ ^[0-9a-f]{2}:[0-9a-f]{2}\.[0-9a-f] ]]; then
      if [ -n "$desc" ] && [ "$has_driver" = "0" ] && echo "$desc" | grep -qE "$RELEVANT_PCI_CLASS"; then
        found=1
        echo "Dispositivo: ${desc} | Driver: FALTANDO | Acao: nenhum driver compilado no kernel para este ID — rode 'kernel-tool menuconfig' e habilite manualmente, ou confira se ha suporte upstream"
      fi
      desc="$line"
      has_driver=0
      continue
    fi
    if [[ "$line" == *"Kernel driver in use:"* ]]; then
      has_driver=1
    fi
  done < <(lspci -nnk 2>/dev/null)
  # ultimo bloco
  if [ -n "$desc" ] && [ "$has_driver" = "0" ] && echo "$desc" | grep -qE "$RELEVANT_PCI_CLASS"; then
    found=1
    echo "Dispositivo: ${desc} | Driver: FALTANDO | Acao: nenhum driver compilado no kernel para este ID — rode 'kernel-tool menuconfig' e habilite manualmente, ou confira se ha suporte upstream"
  fi
  [ "$found" = "0" ] && echo "PCI: todos os dispositivos relevantes tem driver vinculado"
}

usb_report() {
  local found=0
  while IFS= read -r line; do
    # linhas de dispositivo tem "Dev NNN,"; raiz de hub sem driver e raro mas possivel
    if [[ "$line" == *"Dev "* ]] && [[ "$line" != *"Driver="* ]]; then
      found=1
      echo "Dispositivo USB: ${line# } | Driver: FALTANDO"
    fi
  done < <(lsusb -t 2>/dev/null)
  [ "$found" = "0" ] && echo "USB: todos os dispositivos tem driver vinculado"
}

missing_firmware() {
  dmesg 2>/dev/null | grep -oE '(firmware: failed to load [^ ]+|Direct firmware load for [^ ]+ failed)' \
    | sed -E 's/^firmware: failed to load //; s/^Direct firmware load for //; s/ failed.*$//' \
    | sort -u
}

fetch_firmware_file() {
  local fw="$1"
  local dest="${FIRMWARE_DIR}/${fw}"
  install -d "$(dirname "$dest")"
  if wget -q "${FIRMWARE_MIRROR}/${fw}" -O "$dest"; then
    return 0
  else
    rm -f "$dest"
    return 1
  fi
}

firmware_report() {
  local list
  list=$(missing_firmware)
  if [ -z "$list" ]; then
    echo "Firmware: nenhuma falha de carregamento detectada no dmesg atual"
    return
  fi
  local fw
  while IFS= read -r fw; do
    [ -z "$fw" ] && continue
    if [ -f "${FIRMWARE_DIR}/${fw}" ]; then
      echo "Firmware: ${fw} | OK (ja presente)"
    else
      echo "Firmware: ${fw} | FALTANDO"
    fi
  done <<< "$list"
}

firmware_fix() {
  local list
  list=$(missing_firmware)
  if [ -z "$list" ]; then
    echo "Firmware: nenhuma falha de carregamento detectada no dmesg atual"
    return 0
  fi
  local changed=0
  local fw
  while IFS= read -r fw; do
    [ -z "$fw" ] && continue
    [ -f "${FIRMWARE_DIR}/${fw}" ] && continue
    if fetch_firmware_file "$fw"; then
      echo "Firmware: ${fw} | instalado"
      changed=1
    else
      echo "Firmware: ${fw} | NAO ENCONTRADO no mirror oficial — busca manual necessaria"
    fi
  done <<< "$list"
  if [ "$changed" = "1" ]; then
    udevadm trigger 2>/dev/null || true
    udevadm settle 2>/dev/null || true
  fi
}

gpu_delegate() {
  if lspci -nn 2>/dev/null | grep -iE "vga|3d controller" | grep -qi nvidia; then
    if ! lsmod 2>/dev/null | grep -q '^nvidia '; then
      echo "GPU: NVIDIA detectada sem driver proprietario carregado | Acao: rode 'driver-assistant' para instalar"
    fi
  fi
}

main() {
  case "${1:-scan}" in
    scan)
      echo "=== PCI ==="
      pci_report
      echo "=== USB ==="
      usb_report
      echo "=== Firmware ==="
      firmware_report
      gpu_delegate
      ;;
    fix)
      echo "=== Firmware (resolucao automatica) ==="
      firmware_fix
      echo "=== PCI (apos resolucao) ==="
      pci_report
      echo "=== USB ==="
      usb_report
      gpu_delegate
      ;;
    *)
      echo "Uso: hw-assistant [scan|fix]"
      echo "  scan  - so reporta o que falta (nao instala nada)"
      echo "  fix   - baixa firmware faltando e recarrega os dispositivos"
      exit 1
      ;;
  esac
}

main "$@"
