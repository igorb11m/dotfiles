# shellcheck shell=bash
# Bash fallback for containers without zsh - sourced from ~/.bashrc (hook added by install.sh).
[ -f "$HOME/.config/shell/common.sh" ] && . "$HOME/.config/shell/common.sh"
command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"
