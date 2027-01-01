#!/bin/bash
# =============================================================================
# update.sh — штатное обновление машины на Сизифе (rolling).
# Правило: перед dist-upgrade — свежий backup.sh на USB (rolling может подложить мину).
# =============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

read -r -p "Свежий бэкап на USB сделан (./backup.sh <usb>)? [y/N] " answer
[ "$answer" = "y" ] || { echo "Сначала бэкап: $REPO_DIR/backup.sh <usb>"; exit 1; }

echo "==> apt-get update"
sudo apt-get update
echo "==> apt-get dist-upgrade"
sudo apt-get dist-upgrade

echo "==> flatpak update (user)"
flatpak update --user -y || true

# Пересборка боксов под обновившиеся образы — по желанию:
#   * данные box-home сохраняются (это отдельные каталоги),
#   * но пакеты, поставленные ВНУТРИ боксов (LibreOffice, chromium-gost),
#     слетают — для [work] повтори шаги из комментария в distrobox.ini.
# distrobox assemble upgrade --file "$REPO_DIR/distrobox.ini"

echo
echo "Готово. Обновилось ядро или COSMIC — перезапусти сеанс или машину."
echo "Если что-то сломалось: бэкап-USB + переустановка по README (install.sh)."
