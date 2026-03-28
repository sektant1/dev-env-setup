#!/usr/bin/env bash
# 05-dev-tools.sh — pyenv, bun, TypeScript, ferramentas de dev

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

setup_dev_tools() {
    step "Configurando ferramentas de desenvolvimento"

    # ── pyenv ──────────────────────────────────────────────────────────────
    if [ ! -d "$HOME/.pyenv" ]; then
        info "Instalando pyenv..."
        curl https://pyenv.run | bash
    else
        info "pyenv já instalado"
    fi

    export PYENV_ROOT="$HOME/.pyenv"
    export PATH="$PYENV_ROOT/bin:$PATH"
    eval "$(pyenv init -)"

    # Instala Python estável mais recente via pyenv
    local latest_py
    latest_py=$(pyenv install --list | grep -E '^\s+3\.[0-9]+\.[0-9]+$' | tail -1 | xargs)
    if ! pyenv versions | grep -q "$latest_py"; then
        info "Instalando Python $latest_py via pyenv..."
        pyenv install "$latest_py"
        pyenv global "$latest_py"
    else
        info "Python $latest_py já instalado via pyenv"
    fi

    # ── bun ────────────────────────────────────────────────────────────────
    if ! has_cmd bun; then
        if [ "$DISTRO" = "arch" ]; then
            aur_install bun-bin
        else
            info "Instalando bun..."
            curl -fsSL https://bun.sh/install | bash
        fi
    else
        info "bun já instalado"
    fi

    # ── TypeScript global ──────────────────────────────────────────────────
    if ! has_cmd tsc; then
        info "Instalando TypeScript globalmente via npm..."
        sudo npm install -g typescript ts-node
    else
        info "TypeScript já instalado"
    fi

    # ── Ferramentas web globais ────────────────────────────────────────────
    info "Instalando pacotes npm globais..."
    sudo npm install -g prettier eslint

    success "Ferramentas de desenvolvimento configuradas"
}

setup_dev_tools
