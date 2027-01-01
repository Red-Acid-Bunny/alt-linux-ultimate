# alt-preset — переносимый пресет ALT Linux (минимальная основа)

Статус: **v0-черновик**. Ключевые гипотезы проверяются экспериментами — журнал и решения в
[docs/experiments.md](docs/experiments.md).

Минимальная основная система + flatpak + distrobox. Всё конфигурирование — через этот репозиторий:
**правка настроек → коммит → `./install.sh <профиль>`**. Ручные правки вне репозитория запрещены.

## Профили

| Профиль | Машина | Содержимое |
|---------|--------|------------|
| `base`  | обе    | системный минимум packages/base.txt + config/base |
| `home`  | ноутбук | COSMIC (Сизиф/Regular), syncthing, qemu/kvm, flatpak-набор |
| `office`| офис   | шрифты, СКЗИ, корпоративное ПО (этап 3 — заготовка) |

Запуск: `./install.sh [base|home|office] [--dry-run] [--in-container]`.
Повторный прогон идемпотентен: ставится только недостающее, конфиги не затираются
(существующие файлы бэкапятся в ~/.local/share/preset-backup/).

## Структура

```
alt-preset/
├── install.sh                 # идемпотентный установщик (профили, dry-run)
├── update.sh                  # штатное обновление Сизифа + flatpak
├── backup.sh                  # полный бэкап на USB
├── backup-excludes.txt        # исключения rsync для backup.sh
├── distrobox.ini              # боксы: [dev] свой $HOME, [work] общий
├── packages/
│   ├── base.txt               # системный минимум, общий для обеих машин
│   ├── home.txt               # слой ноутбука: COSMIC, syncthing, qemu/kvm
│   └── office.txt             # слой офиса: шрифты, СКЗИ (заготовка)
├── flatpak/
│   ├── base.txt               # пока пусто — base держим чистым
│   ├── home.txt               # zen, obsidian, keepassxc, bottles
│   └── office.txt             # заполняется на этапе 3
├── config/                    # зеркалит $HOME; раздаётся симлинками
│   ├── base/                  # shell, git, nvim — обе машины
│   ├── home/                  # environment.d, cosmic (заполняется после настройки)
│   └── office/                # слой офиса
├── docs/
│   ├── vm-testing.md          # тесты в podman и virt-manager
│   ├── backup-checklist.md    # что и как бэкапить
│   ├── acceptance-checklist.md# критерии готовности пресета
│   └── experiments.md         # ЖУРНАЛ экспериментов и решений (E1–E4)
└── vm-appliance/              # ЗАДАЧА ДЛЯ НЕЙРОАГЕНТА: Windows VM-прибор VPN
    ├── TASK.md                # цель, железные правила, стадии 0–4
    ├── autounattend.xml       # шаблон unattended-установки Win10 LTSC
    ├── PROMPTS.md             # промпты для opencode по этапам
    └── scripts/               # strip-stage.ps1 (вырезание), measure.ps1 (замеры)
```

## Быстрый старт (новая машина / после переустановки)

1. Установить ALT Regular (Сизиф). Разметка: root ext4 + отдельный /home (LVM по желанию).
2. `git clone <url> ~/git/alt-preset`
3. `cd ~/git/alt-preset && ./install.sh home`
4. Выбрать сессию COSMIC на экране входа.

## Политика минимальности

- Новый пакет в packages/*.txt — только коммитом с комментарием «зачем».
- Пользовательское ПО — flatpak (flatpak/*.txt) или distrobox (distrobox.ini).
- Осознанные исключения (демоны с доступом к $HOME, системные VPN-клиенты) помечаются
  комментарием прямо в списке.
- Цель: `rpm -qa` основной ОС — на одну страницу.

## Стратегия $HOME и боксов

- **Общий $HOME**: боксы, которым нужны документы и постоянные конфиги — [work]:
  LibreOffice (Writer/Calc), Chromium-Gost. Конфиги переживают пересоздание бокса.
- **Свой `home=`**: бокс [dev] — кэши npm/pip/cargo не выходят за пределы контейнера.
- Box-home'ы: `~/.local/state/distrobox/` — попадают в бэкап backup.sh.

## COSMIC

- `cosmic-session` из Сизифа; конфиги сеанса: `~/.config/cosmic/` (.ron-файлы).
- Порядок переноса в репо — README в config/home/.config/cosmic/.
- environment.d читается cosmic-session (с COSMIC 1.10).
- Fallback: первые недели не сносить GNOME, идущий с Regular, — страховка на случай
  поломки COSMIC после dist-upgrade.

## Офис

- **LibreOffice** — только Writer и Calc, внутри бокса [work] (p11), ярлыки на хост
  (`exported_apps` в distrobox.ini).
- **MS Office, план A** — Bottles (flatpak) + Office 2016 x86 (VOL-дистрибутив).
  Активация: KMS через ospp.vbs (`/sethst`, `/act`, `/dstatus`) — только корпоративный KMS;
  эмуляторы KMS не используем.
- **MS Office, план B** — Windows VM (virt-manager): стабильность + Visio.
- **Visio (.vsdx)** — лестница: LibreOffice Draw (просмотр) → draw.io (импорт,
  лёгкое редактирование) → VM/RDP (тяжёлое). Журнал E2.
- **Chromium-Gost** — в репо ALT отсутствует: .rpm с github.com/deemru/chromium-gost
  ставится внутрь бокса [work] (порядок — комментарий в distrobox.ini).
- Капчи Яндекс — репутация IP/фингерпринта, структурно не лечится.

## VPN

- Обычные шлюзы заказчиков: **openconnect** + NetworkManager-openconnect
  (packages/base.txt). VPN — системный уровень (tun-интерфейс), в контейнер не прячется —
  осознанное исключение из «софта в flatpak/distrobox».
- Шлюз `london.access.pepsico.com/secure-sva` — **только Windows-клиент** (SSO/SAML + CSD,
  пост-SAML у openconnect не проходит): под него строится **VM-прибор** — задача, правила
  и стадии в [vm-appliance/TASK.md](vm-appliance/TASK.md). Журнал: E3/E4 в experiments.md.
- Дистрибутив клиента — только легальные источники (web-deploy шлюза на Windows-машине,
  офисный ПК); сторонние зеркала не используем.

## Диски и бэкап

- Без шифрования диска (решено), отдельный /home: переустановка = только root-раздел;
  пользовательские flatpak и box-home'ы живут в $HOME и переживают переустановку.
- Бэкап обязателен: `./backup.sh <usb>`, чек-лист — docs/backup-checklist.md.
  На носителе SSH/GPG-ключи → сам USB рекомендую LUKS.

## Документы

- docs/vm-testing.md — podman + virt-manager (генеральная репетиция)
- docs/backup-checklist.md — бэкап и контрольное восстановление
- docs/acceptance-checklist.md — критерии готовности
- docs/experiments.md — журнал: что проверили, что решили, что закрыто
- vm-appliance/TASK.md — задача «минимальная Windows VM для VPN» для нейроагента
