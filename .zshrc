# ==============================================================================
# ENV + ALIASES
# ==============================================================================
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

[ -n "${LANG:-}" ] || export LANG=C.UTF-8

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

# List and optionally delete Git repositories directly under the current directory.
prune-repos() {
    emulate -L zsh

    local repo remotes answer result=0
    local -a repositories=()
    for repo in ./*(ND/); do
        [[ -d "$repo/.git" && ! -L "$repo/.git" ]] || continue
        remotes=$(command git --git-dir "$repo/.git" remote) || continue
        [[ -z "$remotes" ]] && repositories+=("$repo")
    done

    if (( ${#repositories} == 0 )); then
        return 0
    fi

    print -r -- 'Git repositories without remotes'
    printf '  %q\n' "${repositories[@]}"
    read -r 'answer?Delete listed repositories? [y/n] ' </dev/tty || return 1
    [[ "$answer" == [yY] ]] || return 0

    for repo in "${repositories[@]}"; do
        if [[ ! -L "$repo" && -d "$repo/.git" && ! -L "$repo/.git" ]] \
            && remotes=$(command git --git-dir "$repo/.git" remote) \
            && [[ -z "$remotes" ]]; then
            command rm -rf -- "$repo" || result=1
        else
            printf 'Skipped %q because it could no longer be verified as a repository without remotes.\n' "$repo"
            result=1
        fi
    done
    return "$result"
}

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
bindkey -e

bindkey "^[[1;5D" emacs-backward-word   # Ctrl+Left
bindkey "^[[1;5C" emacs-forward-word    # Ctrl+Right
bindkey "^[[H"    beginning-of-line     # Home
bindkey "^[[F"    end-of-line           # End
bindkey "^[[3~"   delete-char           # Delete

# ==============================================================================
# AUTOCOMPLETE MENU
# ==============================================================================
_zcache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
[[ -d $_zcache ]] || mkdir -p "$_zcache"
autoload -Uz compinit
compinit -i -d "$_zcache/zcompdump-$ZSH_VERSION"
unset _zcache

zstyle ':completion:*' menu select

if command -v carapace >/dev/null 2>&1; then
    source <(carapace _carapace zsh)
fi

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
if command -v fzf >/dev/null && _fzf_init="$(fzf --zsh 2>/dev/null)"; then
    eval "$_fzf_init"
else
    _source_first /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/fzf/key-bindings.zsh
    _source_first /usr/share/doc/fzf/examples/completion.zsh /usr/share/fzf/completion.zsh
fi
unset _fzf_init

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
if command -v starship >/dev/null; then
    eval "$(starship init zsh)"
fi
