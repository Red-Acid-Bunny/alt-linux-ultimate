# Алиасы. Новые — коммитом в репо.
alias ll='ls -la --color=auto'
alias grep='grep --color=auto'
alias diff='diff --color=auto'
alias ip='ip -color=auto'
alias g='git'
alias gs='git status -sb'
alias gl='git log --oneline --graph --decorate --all'
# применить пресет одной командой (поправь путь под место клона):
# alias preset-apply='~/git/alt-preset/install.sh home'

# компактный prompt с веткой git
parse_git_branch() { git branch --show-current 2>/dev/null | sed 's/^/ /'; }
PS1='\[\e[1;32m\]\u@\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[33m\]$(parse_git_branch)\[\e[0m\]\$ '
