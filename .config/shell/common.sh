# shellcheck shell=bash
# Shared by zsh and bash - sourced from ~/.zshrc and ~/.config/shell/bash.sh.

case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

# Containers often have no locale - without UTF-8 the prompt glyphs break line editing.
[ -n "${LANG:-}" ] || export LANG=C.UTF-8

export DOTFILES="${DOTFILES:-$HOME/dotfiles}"

# ------------------------------------------------------------------------------
# ALIASES - only when the tool exists, otherwise the plain command keeps working
# ------------------------------------------------------------------------------
if command -v eza >/dev/null 2>&1; then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -l --icons --group-directories-first -g'
    alias la='eza -la --icons --group-directories-first -g'
else
    alias ls='ls --color=auto --group-directories-first'
    alias ll='ls -lh'
    alias la='ls -lah'
fi

if command -v batcat >/dev/null 2>&1; then
    alias cat='batcat'
elif command -v bat >/dev/null 2>&1; then
    alias cat='bat'
fi

alias grep='grep --color=auto'

# Update dotfiles in place (Dev Containers runs install.sh only once per container).
dotup() {
    git -C "$DOTFILES" pull --ff-only && "$DOTFILES/install.sh" "$@"
}
