#!/usr/bin/env bash
# 07-obsidian.sh — Clona vault privado do Obsidian e instala o app

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

# ── Configuração — edite aqui ──────────────────────────────────────────────
OBSIDIAN_REPO="git@github.com:sektant1/obsidian-vault.git"   # ← seu repo privado
OBSIDIAN_DIR="$HOME/obsidian"
# ────────────────────────────────────────────────────────────────────────────

setup_obsidian() {
    step "Configurando Obsidian"

    # ── Instala Obsidian ──────────────────────────────────────────────────
    if ! has_cmd obsidian && ! flatpak list 2>/dev/null | grep -q obsidian; then
        if [ "$DISTRO" = "arch" ]; then
            info "Instalando Obsidian via AUR..."
            aur_install obsidian
        else
            info "Instalando Obsidian via Flatpak..."
            flatpak install -y flathub md.obsidian.Obsidian
        fi
    else
        info "Obsidian já instalado"
    fi

    # ── Clona vault ───────────────────────────────────────────────────────
    if [ -d "$OBSIDIAN_DIR/.git" ]; then
        info "Vault já existe, atualizando..."
        git -C "$OBSIDIAN_DIR" pull
    else
        info "Clonando vault: $OBSIDIAN_REPO → $OBSIDIAN_DIR"
        git clone "$OBSIDIAN_REPO" "$OBSIDIAN_DIR"
    fi

    success "Obsidian configurado — vault em $OBSIDIAN_DIR"
}

setup_obsidian
