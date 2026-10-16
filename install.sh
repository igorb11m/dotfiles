#!/usr/bin/env bash

set -euo pipefail
 
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
 
link() {  # link <plik w repo> <cel w $HOME>
    local src="$DOT/$1" dst="$HOME/$2"
    if [ ! -e "$src" ]; then
        echo "pomijam $1 (brak w repo)"
        return
    fi
    mkdir -p "$(dirname "$dst")"
    ln -sfn "$src" "$dst"
    echo "ok: $2"
}
 
link .zshrc                  .zshrc
link .gitconfig              .gitconfig
link .config/starship.toml   .config/starship.toml
 
echo "Dotfiles zainstalowane."