# ==============================================================================
# ENV + ALIASES (shared with bash)
# ==============================================================================
[ -f ~/.config/shell/common.sh ] && source ~/.config/shell/common.sh

# ==============================================================================
# HISTORY
# ==============================================================================
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE

# ==============================================================================
# KEYBINDS
# ==============================================================================
# Force emacs keymap - zsh silently switches to vi mode when $EDITOR/$VISUAL
# contains "vi" (common in container images).
bindkey -e

bindkey "^[[1;5D" emacs-backward-word   # Ctrl+Left
bindkey "^[[1;5C" emacs-forward-word    # Ctrl+Right
bindkey "^[[H"    beginning-of-line     # Home
bindkey "^[[F"    end-of-line           # End
bindkey "^[[3~"   delete-char           # Delete

# ==============================================================================
# AUTOCOMPLETE MENU
# ==============================================================================
# -i: skip "insecure directories" prompt (root-owned dirs in containers would
# otherwise block the shell on a y/n question).
_zcache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
[[ -d $_zcache ]] || mkdir -p "$_zcache"
autoload -Uz compinit
compinit -i -d "$_zcache/zcompdump-$ZSH_VERSION"
unset _zcache

zstyle ':completion:*' menu select

# ==============================================================================
# LOCAL OVERRIDES (machine-specific, not in repo)
# ==============================================================================
[ -f ~/.zshrc.local ] && source ~/.zshrc.local

# ==============================================================================
# PLUGINS - system packages (Debian/Fedora/Alpine paths) or ~/.local fallback
# ==============================================================================
_source_first() {
    local f
    for f in "$@"; do
        [[ -r $f ]] && { source "$f"; return 0; }
    done
    return 1
}

# GREY SUGGESTION
_source_first \
    /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
    ~/.local/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

# CTRL + R SEARCH (fzf >= 0.48 ships its own integration, older ones use files)
if command -v fzf >/dev/null && fzf --zsh >/dev/null 2>&1; then
    source <(fzf --zsh)
else
    _source_first /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/fzf/key-bindings.zsh
    _source_first /usr/share/doc/fzf/examples/completion.zsh   /usr/share/fzf/completion.zsh
fi

# SYNTAX HIGHLIGHTING - RED WRONG, GREEN OK
# MUST REMAIN LAST PLUGIN
_source_first \
    /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    ~/.local/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

unfunction _source_first

# ==============================================================================
#  STARSHIP
# ==============================================================================
command -v starship >/dev/null && eval "$(starship init zsh)"
