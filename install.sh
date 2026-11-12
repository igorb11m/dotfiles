#!/usr/bin/env bash
# Dotfiles installer - WSL host and dev containers (VS Code "dotfiles.installCommand").
#
#   ./install.sh            links only on host; links + tools inside a container
#   ./install.sh --tools    also install tools (zsh, starship, eza, bat, fzf, plugins)
#   ./install.sh --no-tools links only
#
# Idempotent. An optional step that fails never aborts the rest and never fails
# container creation.
set -uo pipefail

DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
PLUGINS="$HOME/.local/share/zsh/plugins"

log()  { printf '[dotfiles] %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

in_container() {
    [ -f /.dockerenv ] || [ -f /run/.containerenv ] || [ -n "${REMOTE_CONTAINERS:-}${CODESPACES:-}" ]
}

case "${1:-}" in
    --tools)    TOOLS=1 ;;
    --no-tools) TOOLS=0 ;;
    *)          if in_container; then TOOLS=1; else TOOLS=0; fi ;;
esac

# ------------------------------------------------------------------------------
# Links
# ------------------------------------------------------------------------------
link() {  # link <file in repo> <target in $HOME>
    local src="$DOT/$1" dst="$HOME/$2"
    if [ ! -e "$src" ]; then
        log "pomijam $1 (brak w repo)"
        return 0
    fi
    mkdir -p "$(dirname "$dst")"
    # Image may ship its own file (e.g. .zshrc) - keep a backup instead of clobbering it.
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        mv "$dst" "$dst.bak.$(date +%Y%m%d%H%M%S)" && log "backup: ~/$2 -> ~/$2.bak.*"
    fi
    ln -sfn "$src" "$dst" && log "ok: ~/$2"
}

link .zshrc                   .zshrc
link .config/starship.toml    .config/starship.toml
link .config/shell/common.sh  .config/shell/common.sh
link .config/shell/bash.sh    .config/shell/bash.sh
# Git: XDG file, NOT ~/.gitconfig. Dev Containers runs dotfiles BEFORE copying the
# host ~/.gitconfig and skips the copy if the file already exists; it also writes
# its credential.helper there with --global (would land in this repo via symlink).
link .config/git/config       .config/git/config

# ------------------------------------------------------------------------------
# Tools
# ------------------------------------------------------------------------------
if [ "$TOOLS" != 1 ]; then
    for t in zsh starship eza fzf; do have "$t" || log "brak: $t (uruchom ./install.sh --tools)"; done
    log "Dotfiles zainstalowane (bez narzedzi)."
    exit 0
fi

mkdir -p "$BIN"
export PATH="$BIN:$PATH"

if [ "$(id -u)" -eq 0 ]; then
    SUDO="";        ROOT=1
elif have sudo && sudo -n true 2>/dev/null; then
    SUDO="sudo -n"; ROOT=1
else
    SUDO="";        ROOT=0
    log "brak root/sudo bez hasla - pakiety systemowe pominiete, tylko instalacja do ~/.local"
fi

PM_READY=0
pkg_install() {  # pkg_install <pkg>... - each package separately, missing ones are skipped
    [ "$ROOT" = 1 ] || return 1
    local p pm
    if have apt-get; then pm=apt; elif have dnf; then pm=dnf; elif have apk; then pm=apk; else return 1; fi
    if [ "$PM_READY" = 0 ]; then
        case $pm in
            apt) $SUDO env DEBIAN_FRONTEND=noninteractive timeout 180 apt-get update -qq >/dev/null 2>&1 ;;
            apk) $SUDO timeout 180 apk update -q >/dev/null 2>&1 ;;
        esac || log "$pm: update nieudany (offline?)"
        PM_READY=1
    fi
    for p in "$@"; do
        case $pm in
            apt) dpkg -s "$p" >/dev/null 2>&1 && continue
                 $SUDO env DEBIAN_FRONTEND=noninteractive timeout 300 \
                     apt-get install -y -qq --no-install-recommends "$p" >/dev/null 2>&1 ;;
            dnf) $SUDO timeout 300 dnf install -y -q "$p" >/dev/null 2>&1 ;;
            apk) $SUDO timeout 300 apk add -q "$p" >/dev/null 2>&1 ;;
        esac && log "$pm: $p" || log "$pm: $p niedostepny"
    done
}

fetch() {  # fetch <url> <output file>
    if have curl; then curl -fsSL --connect-timeout 10 --max-time 180 -o "$2" "$1"
    elif have wget; then wget -q --timeout=30 -O "$2" "$1"
    else return 1; fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

missing=()
for p in zsh fzf bat eza zsh-autosuggestions zsh-syntax-highlighting; do
    case $p in
        bat) have bat || have batcat || missing+=(bat) ;;
        zsh-*) [ -d "/usr/share/$p" ] || [ -d "/usr/share/zsh/plugins/$p" ] || missing+=("$p") ;;
        *)   have "$p" || missing+=("$p") ;;
    esac
done
[ "${#missing[@]}" -gt 0 ] && pkg_install "${missing[@]}"

# starship - not packaged on older Ubuntu; official installer into ~/.local/bin
if ! have starship; then
    if fetch https://starship.rs/install.sh "$TMP/starship.sh" \
        && sh "$TMP/starship.sh" -y -b "$BIN" >/dev/null 2>&1 && [ -x "$BIN/starship" ]; then
        log "starship -> ~/.local/bin"
    else
        log "starship: instalacja nieudana"
    fi
fi

# eza - not packaged on Ubuntu 22.04; static release binary
if ! have eza; then
    case "$(uname -m)" in
        x86_64)        eza_asset=eza_x86_64-unknown-linux-musl.tar.gz ;;
        aarch64|arm64) eza_asset=eza_aarch64-unknown-linux-gnu.tar.gz ;;
        *)             eza_asset= ;;
    esac
    if [ -n "$eza_asset" ] \
        && fetch "https://github.com/eza-community/eza/releases/latest/download/$eza_asset" "$TMP/eza.tgz" \
        && tar -xzf "$TMP/eza.tgz" -C "$TMP" && install -m 755 "$(find "$TMP" -type f -name eza | head -n1)" "$BIN/eza"; then
        log "eza -> ~/.local/bin"
    else
        log "eza: instalacja nieudana (bedzie zwykle ls)"
    fi
fi

# fzf - fallback without package manager
if ! have fzf && have git; then
    if timeout 120 git clone -q --depth 1 https://github.com/junegunn/fzf "$HOME/.fzf" 2>/dev/null \
        && "$HOME/.fzf/install" --bin >/dev/null 2>&1; then
        ln -sfn "$HOME/.fzf/bin/fzf" "$BIN/fzf" && log "fzf -> ~/.local/bin"
    else
        log "fzf: instalacja nieudana"
    fi
fi

# zsh plugins - fallback into ~/.local/share/zsh/plugins
for p in zsh-autosuggestions zsh-syntax-highlighting; do
    [ -d "/usr/share/$p" ] || [ -d "/usr/share/zsh/plugins/$p" ] || [ -d "$PLUGINS/$p" ] && continue
    have git && timeout 120 git clone -q --depth 1 "https://github.com/zsh-users/$p" "$PLUGINS/$p" 2>/dev/null \
        && log "$p -> ~/.local/share/zsh/plugins" || log "$p: instalacja nieudana"
done

# zsh as login shell (for `docker exec`, ssh, tmux; VS Code uses its own profile)
if have zsh && [ "$ROOT" = 1 ]; then
    zsh_path="$(command -v zsh)"
    me="$(id -un)"
    if [ "$(getent passwd "$me" | cut -d: -f7)" != "$zsh_path" ]; then
        $SUDO chsh -s "$zsh_path" "$me" >/dev/null 2>&1 \
            || $SUDO usermod -s "$zsh_path" "$me" >/dev/null 2>&1 \
            && log "login shell: $zsh_path"
    fi
fi

# bash fallback - prompt + aliases also when zsh could not be installed
if ! grep -qF '# dotfiles-hook' "$HOME/.bashrc" 2>/dev/null; then
    printf '\n# dotfiles-hook\n[ -f "$HOME/.config/shell/bash.sh" ] && . "$HOME/.config/shell/bash.sh"\n' >> "$HOME/.bashrc"
    log "ok: hook w ~/.bashrc"
fi

for t in zsh starship eza fzf; do have "$t" || log "UWAGA: nadal brak $t"; done
log "Dotfiles zainstalowane."
exit 0
