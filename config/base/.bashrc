# ~/.bashrc — тонкая обёртка (живёт в репо alt-preset).
# Содержательная часть — ~/.bashrc.d/*.sh, тоже из репо.
case $- in *i*) ;; *) return ;; esac
for f in "$HOME"/.bashrc.d/*.sh; do
  [ -r "$f" ] && . "$f"
done
