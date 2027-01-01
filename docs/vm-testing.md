# Тестирование пресета

## Уровень 1: podman — логика скрипта и списки пакетов

В контейнере тестируется apt-часть install.sh (имена пакетов, зависимости,
идемпотентность). Сессия, ядро, COSMIC, Wayland, NetworkManager в контейнере
НЕ тестируются — это уровень 2. Хост при этом не затрагивается.

```bash
# Сизиф (основная ветка ноутбука):
podman run --rm -it -v "$PWD":/repo registry.altlinux.org/sisyphus/alt bash
cd /repo
./install.sh home --in-container --dry-run   # прогон без изменений
./install.sh home --in-container             # реальная установка пакетов

# p11 (ветка офисной машины):
podman run --rm -it -v "$PWD":/repo registry.altlinux.org/p11/alt bash
cd /repo && ./install.sh office --in-container
```

Если образ не тянется — уточнить имя: `podman search registry.altlinux.org`
(см. https://www.altlinux.org/Podman).

### Проверка Chromium-Gost rpm на совместимость с ALT (до установки в бокс)

```bash
# скачать .rpm из https://github.com/deemru/chromium-gost/releases
podman run --rm -it -v "$PWD":/repo -v "$PWD":/rpm registry.altlinux.org/p11/alt bash
apt-get install ./chromium-gost-*.rpm    # если ок — та же команда в боксе [work]
```

## Уровень 2: virt-manager — генеральная репетиция

1. VM: 2 vCPU, 4 ГБ RAM, диск 40 ГБ (qcow2); ISO ALT Regular x86_64.
2. Установить с разметкой: root ext4 + отдельный /home ext4 (LVM — по желанию).
3. Снимок «clean»: virt-manager → Snapshots → Take (или `virsh snapshot-create-as`).
4. Передать репозиторий в VM: `scp -r alt-preset/ user@<vm-ip>:~/git/`
5. `./install.sh home` — довести до приёмки (docs/acceptance-checklist.md п.1).
6. Снимок «preset-ready» — «золотой» образ для будущих экспериментов.
7. Перед реальной переустановкой: таймированный полный прогон с
   восстановлением бэкапа (чек-лист приёмки п.5).

### Полезное

- `distrobox assemble create --dry-run --file distrobox.ini` — показать,
  что именно assemble сделает (удобно проверить раскрытие `~` в home= боксов).
- После поломки VM: откат снимка вместо переустановки — экономит вечер.
