# Промпты для нейроагента (opencode) — по одному на этап

Общие правила: агент перед началом читает `vm-appliance/TASK.md` (железные правила)
и `docs/experiments.md` (журнал). Останавливается там, где TASK.md требует останова.
Всё, что делает — фиксирует в журнале. Снапшоты — перед каждым изменением.

## Stage 0 — развёртывание

```
Прочитай vm-appliance/TASK.md и docs/experiments.md. Выполни Stage 0:
ISO Windows 10 LTSC лежит в <ПУТЬ-К-ISO>. Собери unattend-носитель из
vm-appliance/autounattend.xml (заполни TODO: ключ LTSC <КЛЮЧ>, пароль <ПАРОЛЬ>,
публичный ssh-ключ из ~/.ssh/id_ed25519.pub, таймзона "Russian Standard Time";
заполненный unattend в git не коммить). virt-install: имя vpn-win, 2 vCPU,
1024 MiB, qcow2 32 ГБ, диск SATA, NIC e1000e, два CD-ROM (ISO + unattend).
Дождись окончания установки, получи IP через virsh domifaddr, проверь ssh
vmadmin@<ip> (сначала по паролю, затем переключись на ключ). Снапшот
stage0-installed. Запиши результат в docs/experiments.md (E4). Остановись и
покажи итог.
```

## Stage 1 — вырезание

```
VM vpn-win доступна по ssh vmadmin@<ip>. Скопируй vm-appliance/scripts/strip-stage.ps1
в гостя, выполни (Defender НЕ удалять, ключ не передавать), перезагрузи гостя,
дождись ssh. Снимок: vm-appliance/scripts/measure.ps1 в госте + virsh dommemstat
на хосте. Снапшот stage1-stripped. Цифры — в docs/experiments.md (E4, таблица).
Остановись и покажи итог.
```

## Stage 2 — клиент (два шага, человек участвует)

Шаг а):
```
MSI клиента лежит в <ПУТЬ-К-MSI>. Скопируй в гостя, поставь тихо
(msiexec /i client.msi /qn /norestart), проверь Get-Service vpnagentd и наличие
vpncli.exe. Снапшот stage2-client-installed. Покажи статус. Остановись.
```
Шаг б):
```
Запусти vpncli connect london.access.pepsico.com/secure-sva и ОСТАНОВИСЬ:
дальше я вводю SSO+СМС в консоли virt-viewer. Сообщи мне, когда ждать подтверждения.
После моего подтверждения: ipconfig (новый адаптер), ping <ВНУТРЕННИЙ-РЕСУРС>,
снапшот stage2-working-vpn, запись в docs/experiments.md.
```

## Stage 3 — память

```
Сними замер в подключённом состоянии (браузер закрыт). Затем итерации:
1024 → 768 → 512 MiB (virsh setmem или правка XML + перезапуск). После КАЖДОГО
снижения — полный цикл подключения (остановка на SSO для меня) + замер. Если на
очередной итерации SSO/подключение фризит — верни предыдущее значение и остановись.
Снапшот stage3-final, таблица итераций в docs/experiments.md (E4).
```

## Stage 4 — NAT (опционально)

```
По TASK.md Stage 4: ICS на VPN-адаптере → host-only NIC. Если ICS блокируется
политикой шлюза — RRAS-NAT (IPEnableRouter=1, RemoteAccess, rrasmgmt). Команды
маршрутов и DNS route-only для ХОСТА сначала покажи мне текстом, применяй только
после моего подтверждения. Проверка: curl до внутреннего ресурса с хоста.
Снапшот stage4-nat, запись в журнал.
```

## Если posture отверг обрезанную систему

```
VPN перестал подключаться после Stage N. Откатись на stage2-working-vpn.
Дальше — пошаговый режим: применяй пункты strip-stage.ps1 ПО ОДНОМУ, после каждого
— переподключение (я ввожу СМС). Найди минимальный набор, при котором шлюз пускает,
и зафиксируй его в docs/experiments.md как финальный конфиг. Не увлекайся: цель —
минимум RAM при работающем VPN, а не максимум вырезания.
```
