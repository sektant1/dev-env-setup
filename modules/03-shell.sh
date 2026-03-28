#!/usr/bin/env bash
# 03-shell.sh — Configura Zsh + Powerlevel10k como shell padrão

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

setup_shell() {
    step "Configurando shell (Zsh + Powerlevel10k)"

    # Muda shell padrão para zsh
    if [ "$(basename "$SHELL")" != "zsh" ]; then
        local zsh_path
        zsh_path=$(which zsh)
        info "Mudando shell padrão para $zsh_path"
        sudo chsh -s "$zsh_path" "$USER"
    else
        info "Zsh já é o shell padrão"
    fi

    # Powerlevel10k — instalado via AUR no Arch; instala manualmente no Ubuntu
    if [ "$DISTRO" = "ubuntu" ]; then
        local p10k_dir="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k"
        if [ ! -d "$p10k_dir" ]; then
            info "Instalando Powerlevel10k..."

            # Instala oh-my-zsh se não existir
            if [ ! -d "$HOME/.oh-my-zsh" ]; then
                RUNZSH=no CHSH=no sh -c \
                    "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
            fi

            git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$p10k_dir"
        else
            info "Powerlevel10k já instalado"
        fi
    fi

    success "Shell configurado"
}

setup_shell
