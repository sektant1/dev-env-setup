#!/usr/bin/env bash
# 01-packages.sh — Instala pacotes do sistema a partir da lista unificada

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

install_packages() {
    step "Instalando pacotes do sistema"

    local pkg_file="$SETUP_DIR/packages/packages.txt"
    local aur_file="$SETUP_DIR/packages/aur.txt"

    if [ ! -f "$pkg_file" ]; then
        error "Arquivo de pacotes não encontrado: $pkg_file"
        return 1
    fi

    local pkgs
    pkgs=$(parse_packages "$pkg_file")

    if [ "$DISTRO" = "arch" ]; then
        # Habilita multilib para pacotes lib32-*
        if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
            warn "Habilitando repositório multilib..."
            sudo sed -i '/\[multilib\]/,/Include/s/^#//' /etc/pacman.conf
        fi
        sudo pacman -Syu --noconfirm
        pacman_install $pkgs

        # AUR
        if [ -f "$aur_file" ]; then
            local aur_pkgs
            aur_pkgs=$(read_pkg_list "$aur_file")
            if [ -n "$aur_pkgs" ]; then
                aur_install $aur_pkgs
            fi
        fi
    else
        sudo apt-get update
        sudo apt-get upgrade -y
        apt_install $pkgs
    fi

    success "Pacotes instalados"
}

install_packages
