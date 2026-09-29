# ==============================================================================
# HISTORY
# ==============================================================================
HISTFILE=~/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt APPEND_HISTORY        
setopt INC_APPEND_HISTORY      
setopt HIST_IGNORE_ALL_DUPS    
setopt HIST_IGNORE_SPACE

# ==============================================================================
# KEYBDINDS
# ==============================================================================

bindkey "^[[1;5D" backward-word
bindkey "^[[1;5C" forward-word

# ==============================================================================
# ALIASES
# ==============================================================================

alias cat='batcat'
alias ls='eza --icons --group-directories-first'
alias ll='eza -l --icons --group-directories-first -g'
alias la='eza -la --icons --group-directories-first -g'

alias grep='grep --color=auto'

alias fix-NetworkManager='sudo systemctl restart NetworkManager.service'

# ==============================================================================
# AUTOCOMPLETE MENU
# ==============================================================================
autoload -Uz compinit
compinit

zstyle ':completion:*' menu select

# ==============================================================================
# DEBIAN PLUGINS
# ==============================================================================

#GREY SUGGESTION
source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh

# CRTL + R SEARCH 
source /usr/share/doc/fzf/examples/key-bindings.zsh
source /usr/share/doc/fzf/examples/completion.zsh

# SYNTAX HIGHLIGHTING - RED WRONG, GREEN OK
# MUST REMAIN LAST
source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

# ==============================================================================
#  STARSHIP
# ==============================================================================
eval "$(starship init zsh)"
alias config='/usr/bin/git --git-dir=/home/igor/.cfg/ --work-tree=/home/igor'
