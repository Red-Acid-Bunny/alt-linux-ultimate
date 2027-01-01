# Чек-лист бэкапа

Цель: восстановление за один вечер. Скрипт: `./backup.sh /run/media/$USER/<usb>`.
Носитель — USB. На бэкапе окажутся SSH/GPG-ключи и PSK Wi-Fi, поэтому сам
носитель рекомендую держать зашифрованным (LUKS).

## Подготовка USB с LUKS (один раз, /dev/sdX — проверь через lsblk!)

```bash
sudo cryptsetup luksFormat /dev/sdX
sudo cryptsetup open /dev/sdX backup
sudo mkfs.ext4 /dev/mapper/backup
# смонтировать (в файловом менеджере или: mount /dev/mapper/backup /mnt/backup)
# после работы: sudo cryptsetup close backup
```

## Перед переустановкой ноутбука — по порядку

1. `git push` репозитория alt-preset (настроек на носителе недостаточно —
   репо должен жить и вне ноутбука).
2. `./backup.sh <usb>` (займёт время; исключения — в backup-excludes.txt).
3. **Контрольное восстановление выборки** — до переустановки, не после:
   - `diff -r <usb>/alt-backup/<host>-<дата>/home/Documents ~/Documents-проверка` (выборочно);
   - открыть kdbx из копии KeePassXC;
   - tar-выборка: распаковать пару файлов из ~/.config и убедиться, что не битые.

## Что backup.sh делает сам

- rsync $HOME с правами/ACL/xattr (`-aHAX`), исключения из backup-excludes.txt;
- ~/.ssh и ~/.gnupg — частью $HOME;
- списки: rpm -qa, flatpak, distrobox, crontab, unit-файлы, NM-подключения;
- выборку /etc: fstab, sources.list.d, NM system-connections (PSK Wi-Fi внутри).

## Ручные позиции (пройтись глазами до переустановки)

- [ ] KeePassXC: база .kdbx лежит в ~/Documents/sync/ → попадает в rsync
- [ ] Obsidian: хранилища в ~/Documents → попадают
- [ ] Zen: включён Firefox Sync (закладки/пароли) — включить ДО бэкапа и проверить вход
- [ ] Chromium-Gost: профиль в общем $HOME бокса work → ~/.config/chromium-gost попадает
- [ ] Bottles (MS Office): префиксы в ~/.var/app/com.usebottles.bottles → попадают (кроме cache)
- [ ] Телефон: после переустановки перепривязать syncthing (ID устройств сбросятся)
- [ ] Диски VM (.qcow2, .local/share/libvirt/images) — исключены; нужные — вручную
- [ ] Почта/профили приложений, которых нет в этом списке — добавить пунктами сюда

## Регулярность

- еженедельно + **обязательно** перед каждым `./update.sh` (Сизиф rolling);
- носитель хранить не рядом с ноутбуком;
- место на USB: следить `du -sh <usb>/alt-backup/*`, старые даты удалять руками.
