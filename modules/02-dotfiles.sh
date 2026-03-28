#!/usr/bin/env bash
# 02-dotfiles.sh — Instala dotfiles: seus (bare repo) ou ML4W

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

MY_DOTFILES_REPO="git@github.com:sektant1/arch-dotfiles.git"
DOTFILES_DIR="$HOME/.dotfiles"

# ── Menu de seleção ──────────────────────────────────────────────────────────
pick_dotfiles() {
    echo ""
    echo "  Qual dotfiles deseja instalar?"
    echo ""
    echo "  1) Meus dotfiles  ($MY_DOTFILES_REPO)"
    echo "  2) ML4W           (Hyprland — instalador oficial)"
    echo "  0) Pular"
    echo ""
    echo -en "${YELLOW}  Escolha [1/2/0]:${NC} "
    read -r choice
    echo ""
    case "$choice" in
        1) install_my_dotfiles ;;
        2) install_ml4w ;;
        0) info "Dotfiles pulados." ;;
        *) warn "Opção inválida. Pulando dotfiles." ;;
    esac
}

# ── Opção 1: Meus dotfiles (bare repo) ──────────────────────────────────────
install_my_dotfiles() {
    step "Instalando meus dotfiles (bare repo)"

    if [ -d "$DOTFILES_DIR" ]; then
        warn "Diretório $DOTFILES_DIR já existe, pulando clone."
    else
        info "Clonando bare repo: $MY_DOTFILES_REPO"
        git clone --bare "$MY_DOTFILES_REPO" "$DOTFILES_DIR"
    fi

    dotfiles() { git --git-dir="$DOTFILES_DIR" --work-tree="$HOME" "$@"; }

    info "Aplicando dotfiles no HOME..."
    if ! dotfiles checkout 2>/dev/null; then
        warn "Conflitos encontrados. Fazendo backup em ~/.dotfiles-backup/"
        mkdir -p "$HOME/.dotfiles-backup"
        dotfiles checkout 2>&1 \
            | grep '^\s' \
            | awk '{print $1}' \
            | xargs -I{} bash -c \
                'mkdir -p "'"$HOME"'/.dotfiles-backup/$(dirname {})" && mv "'"$HOME"'/{}" "'"$HOME"'/.dotfiles-backup/{}"'
        dotfiles checkout
    fi

    dotfiles config status.showUntrackedFiles no
    success "Meus dotfiles aplicados"
}

# ── Opção 2: ML4W ────────────────────────────────────────────────────────────
install_ml4w() {
    step "Instalando ML4W dotfiles"

    if [ "$DISTRO" != "arch" ]; then
        warn "ML4W é oficialmente suportado apenas em Arch-based. Continuando mesmo assim..."
    fi

    local ml4w_dir="$HOME/.config/ml4w-hyprland"

    if [ -d "$ml4w_dir" ]; then
        info "ML4W já instalado em $ml4w_dir"
        return
    fi

    # ML4W usa o próprio instalador via yay/paru (AUR: ml4w-hyprland)
    if [ "$DISTRO" = "arch" ]; then
        info "Instalando ml4w-hyprland via AUR..."
        aur_install ml4w-hyprland

        info "Executando instalador ML4W..."
        # O pacote instala o binário ml4w-hyprland-setup
        if has_cmd ml4w-hyprland-setup; then
            ml4w-hyprland-setup
        else
            warn "Instalador ml4w-hyprland-setup não encontrado no PATH."
            warn "Execute manualmente: ml4w-hyprland-setup"
        fi
    else
        info "Clonando ML4W manualmente (não-Arch)..."
        git clone --depth=1 https://github.com/mylinuxforwork/dotfiles.git "$ml4w_dir"
        warn "ML4W clonado em $ml4w_dir. Execute o instalador manualmente:"
        warn "  cd $ml4w_dir && ./install.sh"
    fi

    success "ML4W configurado"
}

# ── Suporte a flag não-interativa: DOTFILES_CHOICE=1|2|skip ─────────────────
setup_dotfiles() {
    step "Configurando dotfiles"

    case "${DOTFILES_CHOICE:-}" in
        1|my)    install_my_dotfiles ;;
        2|ml4w)  install_ml4w ;;
        skip)    info "Dotfiles pulados (DOTFILES_CHOICE=skip)." ;;
        *)       pick_dotfiles ;;
    esac
}

setup_dotfiles
