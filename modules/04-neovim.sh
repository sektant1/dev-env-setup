#!/usr/bin/env bash
# 04-neovim.sh — Builda Neovim nightly from source

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

NVIM_SRC="$HOME/.local/src/neovim"
NVIM_INSTALL_PREFIX="/usr/local"

setup_neovim() {
    step "Configurando Neovim (build from source)"

    # ── Dependências de build ─────────────────────────────────────────────
    if [ "$DISTRO" = "arch" ]; then
        pacman_install base-devel cmake unzip ninja curl
    else
        apt_install build-essential cmake unzip ninja-build curl gettext
    fi

    # ── Clona ou atualiza ─────────────────────────────────────────────────
    if [ -d "$NVIM_SRC/.git" ]; then
        info "Atualizando fonte do Neovim..."
        git -C "$NVIM_SRC" fetch origin nightly
        git -C "$NVIM_SRC" reset --hard origin/nightly
    else
        info "Clonando Neovim nightly..."
        git clone --depth=1 --branch nightly \
            https://github.com/neovim/neovim.git "$NVIM_SRC"
    fi

    # ── Build ─────────────────────────────────────────────────────────────
    info "Compilando Neovim (isso pode demorar alguns minutos)..."
    cmake -S "$NVIM_SRC" -B "$NVIM_SRC/build" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$NVIM_INSTALL_PREFIX"

    cmake --build "$NVIM_SRC/build" --parallel "$(nproc)"

    info "Instalando Neovim em $NVIM_INSTALL_PREFIX..."
    sudo cmake --install "$NVIM_SRC/build"

    info "Versão instalada: $(nvim --version | head -1)"

    # ── NvChad ────────────────────────────────────────────────────────────
    if [ -d "$HOME/.config/nvchad" ]; then
        info "Config NvChad encontrada via dotfiles"
    else
        warn "~/.config/nvchad não encontrado — aplique os dotfiles primeiro (módulo 02)"
    fi

    success "Neovim configurado"
}

setup_neovim
