#!/bin/bash
# =============================================================================
# install.sh — идемпотентный установщик пресета «минимальный ALT»
#
# Использование:
#   ./install.sh [base|home|office] [--dry-run] [--in-container]
#
#   base   — только общая основа (packages/base.txt + config/base)
#   home   — основа + слой ноутбука: COSMIC, syncthing, qemu/kvm, flatpak
#   office — основа + офисный слой (шрифты, СКЗИ — заполняется на этапе 3)
#
# Идемпотентность (повторный прогон ничего не ломает):
#   * rpm-пакеты ставятся только при отсутствии (проверка rpm -q);
#   * flatpak-приложения — только если ещё не установлены;
#   * distrobox assemble по умолчанию не пересоздаёт существующие боксы
#     (replace=false в манифесте);
#   * существующий конфиг, не являющийся нашим симлинком, копируется в
#     ~/.local/share/preset-backup/<дата>/, затем ставится симлинк в репо.
#
# Флаг --in-container — для тестов в podman (docs/vm-testing.md):
#   пропускает flatpak/distrobox/systemctl и не требует $HOME пользователя.
# =============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROFILE="base"
DRY_RUN=0
IN_CONTAINER=0
FAILED_PKGS=()
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$HOME/.local/share/preset-backup/$TIMESTAMP"

for arg in "$@"; do
  case "$arg" in
    base|home|office) PROFILE="$arg" ;;
    --dry-run)        DRY_RUN=1 ;;
    --in-container)   IN_CONTAINER=1 ;;
    *)
      echo "Неизвестный аргумент: $arg"
      echo "Использование: $0 [base|home|office] [--dry-run] [--in-container]"
      exit 1
      ;;
  esac
done

info() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m  %s\n' "$*"; }
fail() { printf '\033[1;31m[✗]\033[0m  %s\n' "$*" >&2; }

# единая точка исполнения: с --dry-run команды только печатаются
run() {
  if [ "$DRY_RUN" = 1 ]; then info "(dry-run) $*"; else "$@"; fi
}

# ------------------------------ проверки ------------------------------------
if [ ! -f /etc/altlinux-release ]; then
  fail "Это не ALT Linux (/etc/altlinux-release не найден)."
  exit 1
fi
info "Система: $(cat /etc/altlinux-release) | профиль: $PROFILE"

if [ "$(id -u)" -eq 0 ] && [ "$IN_CONTAINER" = 0 ]; then
  fail "Не запускай под root: скрипт раскладывает конфиги в \$HOME пользователя."
  exit 1
fi

SUDO=""
if [ "$(id -u)" -ne 0 ]; then
  if [ "$IN_CONTAINER" = 1 ]; then
    warn "Режим контейнера: apt-get пойдёт от текущего пользователя (ожидается root)."
  else
    SUDO="sudo"
    sudo -v   # кешируем sudo-пароль один раз на весь прогон
  fi
fi

# парсер списков: срезаем комментарии (в т.ч. в конце строки), пустые — вон
read_list() {
  sed 's/[[:space:]]*#.*//' "$1" | awk '{$1=$1; print}' | grep -v '^$' || true
}

# ------------------------- 1. системные пакеты -------------------------------
# Формат packages/*.txt: одно имя пакета в строке; строки с # — комментарии.
install_packages() {
  local list_file="$1" p
  if [ ! -f "$list_file" ]; then warn "Нет файла $list_file — пропускаю"; return 0; fi

  local to_install=()
  while IFS= read -r p; do
    if rpm -q "$p" >/dev/null 2>&1; then
      info "уже стоит: $p"
    else
      to_install+=("$p")
    fi
  done < <(read_list "$list_file")

  if [ "${#to_install[@]}" -eq 0 ]; then
    info "все пакеты из $(basename "$list_file") уже на месте"
    return 0
  fi

  info "ставлю из $(basename "$list_file"): ${to_install[*]}"
  if run $SUDO apt-get install -y "${to_install[@]}"; then
    return 0
  fi

  # Батч не прошёл (обычно из-за одного неверного имени) — идём по одному,
  # чтобы установка продолжилась, а ошибки собрались в итог.
  warn "батч не прошёл, пробую по одному"
  for p in "${to_install[@]}"; do
    if rpm -q "$p" >/dev/null 2>&1; then continue; fi
    if run $SUDO apt-get install -y "$p"; then
      info "ок: $p"
    else
      fail "не установился: $p (поиск имени: apt-cache search $p)"
      FAILED_PKGS+=("$p")
    fi
  done
}

# ----------------------------- 2. flatpak ------------------------------------
install_flatpaks() {
  local list_file="$1" app
  if [ ! -f "$list_file" ]; then warn "Нет файла $list_file — пропускаю"; return 0; fi
  if [ "$IN_CONTAINER" = 1 ]; then warn "Контейнер: flatpak пропускаю"; return 0; fi

  # Flathub на уровне пользователя: обновления без sudo, а при отдельном /home
  # на LVM приложения переживают переустановку root-раздела.
  if ! flatpak remotes --user 2>/dev/null | grep -q '^flathub'; then
    info "подключаю Flathub (user)"
    run flatpak remote-add --user --if-not-exists flathub \
      https://flathub.org/repo/flathub.flatpakrepo
  fi

  while IFS= read -r app; do
    if flatpak info --user "$app" >/dev/null 2>&1; then
      info "flatpak уже стоит: $app"
    elif run flatpak install --user -y flathub "$app"; then
      info "ок: $app"
    else
      fail "flatpak не установился: $app (поиск: flatpak search <имя>)"
      FAILED_PKGS+=("flatpak:$app")
    fi
  done < <(read_list "$list_file")
}

# ---------------------------- 3. distrobox -----------------------------------
create_boxes() {
  if [ "$IN_CONTAINER" = 1 ]; then warn "Контейнер: distrobox пропускаю"; return 0; fi
  if ! command -v distrobox >/dev/null 2>&1; then
    warn "distrobox не установлен — боксы пропущены (исправь ошибки выше, перезапусти)"
    return 0
  fi
  if [ ! -f "$REPO_DIR/distrobox.ini" ]; then return 0; fi

  info "distrobox assemble create (существующие боксы не пересоздаются)"
  # Проверка вхолостую: distrobox assemble create --dry-run --file ...
  if ! run distrobox assemble create --file "$REPO_DIR/distrobox.ini"; then
    warn "часть боксов не создалась — перезапусти скрипт, он идемпотентен"
  fi
}

# ----------------------------- 4. конфиги ------------------------------------
# config/<профиль>/ зеркалит $HOME:
#   config/base/.config/git/config → ~/.config/git/config (симлинк в репо).
link_file() {
  local src="$1" dst="$2" rel
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    info "конфиг уже на месте: $dst"
    return 0
  fi
  # реальный существующий файл — бэкапим, чтобы ничего не терять
  if [ -e "$dst" ] && [ ! -L "$dst" ]; then
    rel="${dst#"$HOME"/}"
    [ "$DRY_RUN" = 1 ] || mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
    warn "конфиг существует, бэкаплю: $dst → $BACKUP_DIR/$rel"
    run mv "$dst" "$BACKUP_DIR/$rel"
  fi
  run ln -s "$src" "$dst"
}

apply_config_tree() {
  local root="$1" f rel
  [ -d "$root" ] || { warn "Нет каталога $root — пропускаю"; return 0; }
  while IFS= read -r -d '' f; do
    rel="${f#"$root/"}"
    case "$rel" in
      *.md|*.gitkeep) continue ;;   # документацию в $HOME не раздаём
    esac
    link_file "$f" "$HOME/$rel"
  done < <(find "$root" -type f -print0)
}

# ------------------------------ порядок --------------------------------------
info "apt-get update"
run $SUDO apt-get update

install_packages "$REPO_DIR/packages/base.txt"
install_packages "$REPO_DIR/packages/$PROFILE.txt"
install_flatpaks   "$REPO_DIR/flatpak/$PROFILE.txt"
create_boxes

apply_config_tree "$REPO_DIR/config/base"
apply_config_tree "$REPO_DIR/config/$PROFILE"

# пользовательские юниты (если появятся) приходят через config/*/.config/systemd/user
if [ "$IN_CONTAINER" = 0 ] && [ "$DRY_RUN" = 0 ]; then
  systemctl --user daemon-reload || true
fi

# -------------------------------- итог ---------------------------------------
echo
if [ "${#FAILED_PKGS[@]}" -gt 0 ]; then
  warn "не установилось (${#FAILED_PKGS[@]}): ${FAILED_PKGS[*]}"
  warn "проверь имена, закоммить исправление в packages/ или flatpak/"
else
  info "готово: пакеты на месте, конфиги разложены, боксы собраны"
fi
cat <<'EOF'

Ручные шаги (по одному разу на машину):
  * выбрать сессию COSMIC на экране входа, перезапустить сеанс;
  * syncthing: systemctl --user enable --now syncthing.service
    (веб-интерфейс: http://127.0.0.1:8384);
  * WireGuard: nmcli connection import type wireguard file <conf>;
  * openconnect (обычные VPN заказчиков): nm-connection-editor, тип Cisco AnyConnect;
  * шлюз PepsiCo — НЕ через openconnect: только Windows VM-прибор (vm-appliance/TASK.md);
  * Chromium-Gost: порядок — комментарий в distrobox.ini (секция [work]);
  * MS Office: Bottles + Office 2016 (README, раздел «Офис»).
EOF
