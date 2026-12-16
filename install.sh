#!/usr/bin/env bash
# Zsh and Starship installer for hosts and Dev Containers.
#   ./install.sh            links config and installs missing tools in containers
#   ./install.sh --tools    links config and installs missing shell tools and Zsh plugins
#   ./install.sh --no-tools links .zshrc and starship.toml only
#
# Failed tool installs are reported without blocking container creation.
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
link_config() {
    local src="$DOT/$1" dst="$HOME/$1" backup
    if [ ! -f "$src" ]; then
        log "Missing config in the repo: $1"
        return 1
    fi
    mkdir -p "$(dirname "$dst")" || return 1
    # An image may ship its own .zshrc. Preserve it before linking ours.
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        if [ ! -f "$dst" ]; then
            log "Expected a file at $dst"
            return 1
        fi
        backup="$(mktemp "$dst.bak.XXXXXXXX")" || return 1
        mv "$dst" "$backup" || return 1
        log "Backed up $dst to $backup"
    fi
    ln -sfn "$src" "$dst" && log "Linked ~/$1"
}

link_config .zshrc || exit 1
link_config .config/starship.toml || exit 1

# ------------------------------------------------------------------------------
# Tools
# ------------------------------------------------------------------------------
export PATH="$BIN:$PATH"

if [ "$TOOLS" != 1 ]; then
    for t in zsh starship eza fzf carapace; do have "$t" || log "Missing $t. Run ./install.sh --tools to install it."; done
    have bat || have batcat || log "Missing bat. Run ./install.sh --tools to install it."
    log "Installed the Zsh and Starship configuration."
    exit 0
fi

mkdir -p "$BIN"

if [ "$(id -u)" -eq 0 ]; then
    SUDO="";        ROOT=1
elif have sudo && sudo -n true 2>/dev/null; then
    SUDO="sudo -n"; ROOT=1
else
    SUDO="";        ROOT=0
    log "System packages require root or passwordless sudo. Trying user-local installs where available."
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
        esac || log "$pm: failed to update package lists"
        PM_READY=1
    fi
    for p in "$@"; do
        case $pm in
            apt) dpkg -s "$p" >/dev/null 2>&1 && continue
                 $SUDO env DEBIAN_FRONTEND=noninteractive timeout 300 \
                     apt-get install -y -qq --no-install-recommends "$p" >/dev/null 2>&1 ;;
            dnf) $SUDO timeout 300 dnf install -y -q "$p" >/dev/null 2>&1 ;;
            apk) $SUDO timeout 300 apk add -q "$p" >/dev/null 2>&1 ;;
        esac && log "$pm: installed $p" || log "$pm: failed to install $p"
    done
}

fetch() {  # fetch <url> <output file>
    if have curl; then curl -fsSL --connect-timeout 10 --max-time 180 -o "$2" "$1"
    elif have wget; then wget -q --timeout=30 -O "$2" "$1"
    else return 1; fi
}

missing=()
for p in zsh fzf eza; do
    have "$p" || missing+=("$p")
done
have bat || have batcat || missing+=(bat)
for p in zsh-autosuggestions zsh-syntax-highlighting; do
    [ -d "/usr/share/$p" ] || [ -d "/usr/share/zsh/plugins/$p" ] || [ -d "$PLUGINS/$p" ] || missing+=("$p")
done
[ "${#missing[@]}" -gt 0 ] && pkg_install "${missing[@]}"

TMP=
if ! have starship || ! have eza || ! have carapace; then
    if TMP="$(mktemp -d)"; then
        trap 'rm -rf "$TMP"' EXIT
    fi
fi

# Use the official Starship installer for the user-local install.
if ! have starship; then
    if [ -n "$TMP" ] \
        && fetch https://starship.rs/install.sh "$TMP/starship.sh" \
        && sh "$TMP/starship.sh" -y -b "$BIN" >/dev/null 2>&1 \
        && [ -x "$BIN/starship" ]; then
        log "starship -> ~/.local/bin"
    else
        log "Failed to install Starship."
    fi
fi

# eza - not packaged on Ubuntu 22.04; release binary fallback
if ! have eza; then
    case "$(uname -m)" in
        x86_64)        eza_asset=eza_x86_64-unknown-linux-musl.tar.gz ;;
        aarch64|arm64) eza_asset=eza_aarch64-unknown-linux-gnu.tar.gz ;;
        *)             eza_asset= ;;
    esac
    if [ -n "$TMP" ] && [ -n "$eza_asset" ] \
        && fetch "https://github.com/eza-community/eza/releases/latest/download/$eza_asset" "$TMP/eza.tgz" \
        && tar -xzf "$TMP/eza.tgz" -C "$TMP" \
        && install -m 755 "$(find "$TMP" -type f -name eza | head -n1)" "$BIN/eza"; then
        log "eza -> ~/.local/bin"
    else
        log "Failed to install eza. Zsh will use ls."
    fi
fi

# Install the pinned Carapace release into ~/.local/bin.
if ! have carapace; then
    carapace_version=1.8.6
    case "$(uname -sm)" in
        "Linux x86_64")                carapace_arch=amd64 ;;
        "Linux aarch64"|"Linux arm64") carapace_arch=arm64 ;;
        "Linux i386"|"Linux i686")     carapace_arch=386 ;;
        *)                             carapace_arch= ;;
    esac
    carapace_release="https://github.com/carapace-sh/carapace-bin/releases/download/v$carapace_version"
    carapace_asset="carapace-bin_${carapace_version}_linux_$carapace_arch.tar.gz"
    if [ -z "$carapace_arch" ]; then
        log "No Carapace release archive for $(uname -sm)."
    elif [ -n "$TMP" ] \
        && fetch "$carapace_release/$carapace_asset" "$TMP/carapace.tgz" \
        && tar -xzf "$TMP/carapace.tgz" -C "$TMP" carapace \
        && install -m 755 "$TMP/carapace" "$BIN/carapace"; then
        log "carapace -> ~/.local/bin"
    else
        log "Failed to install Carapace."
    fi
fi

# fzf - fallback without package manager
if ! have fzf && have git; then
    if timeout 120 git clone -q --depth 1 https://github.com/junegunn/fzf "$HOME/.fzf" 2>/dev/null \
        && "$HOME/.fzf/install" --bin >/dev/null 2>&1; then
        ln -sfn "$HOME/.fzf/bin/fzf" "$BIN/fzf" && log "fzf -> ~/.local/bin"
    else
        log "Failed to install fzf."
    fi
fi

# zsh plugins - fallback into ~/.local/share/zsh/plugins
for p in zsh-autosuggestions zsh-syntax-highlighting; do
    [ -d "/usr/share/$p" ] || [ -d "/usr/share/zsh/plugins/$p" ] || [ -d "$PLUGINS/$p" ] && continue
    have git && timeout 120 git clone -q --depth 1 "https://github.com/zsh-users/$p" "$PLUGINS/$p" 2>/dev/null \
        && log "$p -> ~/.local/share/zsh/plugins" || log "Failed to install $p."
done

for t in zsh starship eza fzf carapace; do have "$t" || log "Warning: $t is still missing."; done
have bat || have batcat || log "Warning: bat is still missing."
log "Installed the Zsh and Starship configuration."
exit 0
