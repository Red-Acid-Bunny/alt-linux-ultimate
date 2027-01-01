# Конфиги COSMIC (~/.config/cosmic/*.ron)

Файлы сеанса COSMIC — машинные (.ron), руками их не пишем. Порядок переноса
в репозиторий:

1. Установить пресет, войти в сессию COSMIC.
2. Настроить всё в GUI один раз (панель, лаунчер, обои, расширения).
3. `cp -a ~/.config/cosmic/. <репо>/config/home/.config/cosmic/`
4. `git add -A && git commit -m "cosmic: начальная настройка"`

`install.sh` раздаст их обратно симлинками (существующие файлы перед заменой
бэкапятся в ~/.local/share/preset-backup/).
