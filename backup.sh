#!/bin/bash
# =============================================================================
# backup.sh — полный бэкап на USB-носитель (см. docs/backup-checklist.md).
#
# Использование: ./backup.sh /run/media/$USER/BACKUP
#
# Что попадает:
#   * $HOME целиком (rsync -aHAX: права, жёсткие ссылки, ACL, xattr)
#     с исключениями из backup-excludes.txt — кэши, образы VM, контейнеры;
#   * ~/.ssh и ~/.gnupg — как часть $HOME (! на носителе — ключи: USB лучше LUKS);
#   * списки состояния: rpm -qa, flatpak, distrobox, crontab, unit-файлы, NM;
#   * выборка из /etc: fstab, репозитории apt, подключения NetworkManager.
#
# Box-home'ы distrobox (~/.local/state/distrobox/) — внутри $HOME, поэтому
# попадают автоматически. Конфиги flatpak-приложений (~/.var/app) тоже.
# =============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET="${1:?Укажи точку монтирования USB: ./backup.sh /run/media/$USER/BACKUP}"
STAMP="$(date +%F)"
DEST="$TARGET/alt-backup/$(hostname)-$STAMP"

[ -d "$TARGET" ] || { echo "Точка монтирования $TARGET не существует"; exit 1; }
mountpoint -q "$TARGET" || echo "[!] $TARGET не является точкой монтирования — продолжаю"

mkdir -p "$DEST/home" "$DEST/system"

echo "==> домашний каталог → $DEST/home/"
rsync -aHAX --numeric-ids --info=progress2 \
      --exclude-from="$REPO_DIR/backup-excludes.txt" \
      "$HOME/" "$DEST/home/"

echo "==> списки состояния системы → $DEST/system/"
rpm -qa --qf '%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n' | sort > "$DEST/system/rpm-qa.txt"
rpm -qa --last > "$DEST/system/rpm-last.txt" || true
flatpak list --user --all --columns=application,version,origin \
  > "$DEST/system/flatpak.txt" 2>/dev/null || true
distrobox list > "$DEST/system/distrobox.txt" 2>/dev/null || true
crontab -l > "$DEST/system/crontab.txt" 2>/dev/null || true
systemctl --user list-unit-files > "$DEST/system/user-units.txt"
systemctl list-unit-files --state=enabled > "$DEST/system/system-enabled-units.txt"
nmcli -g NAME,TYPE,DEVICE connection show > "$DEST/system/network-connections.txt" || true

echo "==> выборка из /etc → $DEST/etc/"
rsync -aR /etc/fstab /etc/apt/sources.list /etc/apt/sources.list.d "$DEST/" 2>/dev/null || true
rsync -aR /etc/NetworkManager/system-connections "$DEST/" 2>/dev/null || true
# там лежат PSK Wi-Fi — закрыть от чужих глаз на носителе
chmod -R go-rwx "$DEST/etc/NetworkManager" 2>/dev/null || true

echo
du -sh "$DEST"
echo "Готово: $DEST"
echo
echo "[!] На носителе теперь SSH/GPG-ключи и пароли Wi-Fi. USB без LUKS?"
echo "    Прими решение: sudo cryptsetup luksFormat <диск> (docs/backup-checklist.md)"
echo "[!] До переустановки проверь восстановление выборки (чек-лист, п.3)."
