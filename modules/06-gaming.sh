#!/usr/bin/env bash
# 06-gaming.sh — Gaming: Wine, kernel (zen/cachyos/ambos), Intel UHD 620, gamemode

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

setup_gaming() {
    step "Configurando ambiente de gaming (Wine / WC3 / Intel UHD 620)"

    if [ "$DISTRO" = "arch" ]; then
        _install_zen
        _install_cachyos
        _update_bootloader
        _setup_dxvk
        _setup_proton_ge
    else
        warn "Gaming avançado (kernel zen, DXVK, Proton-GE) não configurado automaticamente no Ubuntu."
        warn "Instale manualmente ou use a PPA do Lutris/Heroic."
    fi

    _setup_gamemode
    _setup_wc3_prefix
    _setup_sysctl_tweaks

    success "Ambiente de gaming configurado"
}

# ── Seleção de kernel ─────────────────────────────────────────────────────────
_pick_kernel() {
    local zen_ok=false
    local cachyos_ok=false
    pacman -Qq linux-zen &>/dev/null         && zen_ok=true
    pacman -Qq linux-cachyos &>/dev/null     && cachyos_ok=true

    if [ "$zen_ok" = true ] && [ "$cachyos_ok" = true ]; then
        info "Kernels linux-zen e linux-cachyos já instalados — pulando"
        return
    fi

    echo ""
    echo "  Qual kernel instalar?"
    echo ""
    echo "  1) linux-zen      (Arch repo — baixa latência, bom para gaming)"
    echo "  2) linux-cachyos  (CachyOS repo — altamente otimizado, BORE scheduler)"
    echo "  3) Ambos          (escolhidos no GRUB a cada boot)"
    echo "  0) Pular"
    echo ""
    echo -en "${YELLOW}  Escolha [1/2/3/0]:${NC} "
    read -r choice
    echo ""

    case "$choice" in
        1) _install_zen ;;
        2) _install_cachyos ;;
        3) _install_zen; _install_cachyos ;;
        0) info "Kernel extra pulado." ; return ;;
        *) warn "Opção inválida. Pulando instalação de kernel." ; return ;;
    esac

    _update_bootloader
}

_install_zen() {
    if pacman -Qq linux-zen &>/dev/null; then
        info "linux-zen já instalado"
        return
    fi
    info "Instalando linux-zen..."
    pacman_install linux-zen linux-zen-headers
}

_install_cachyos() {
    if pacman -Qq linux-cachyos &>/dev/null; then
        info "linux-cachyos já instalado"
        return
    fi

    # Adiciona repositório CachyOS se ainda não estiver presente
    if ! grep -q '^\[cachyos\]' /etc/pacman.conf; then
        info "Adicionando repositório CachyOS..."

        # Importa chaves
        sudo pacman-key --recv-keys F3B607488DB35A47 --keyserver keyserver.ubuntu.com
        sudo pacman-key --lsign-key F3B607488DB35A47

        # Instala pacotes de configuração do repo
        sudo pacman -U --noconfirm \
            "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos-keyring-20240331-1-any.pkg.tar.zst" \
            "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos-mirrorlist-18-1-any.pkg.tar.zst" \
            "https://mirror.cachyos.org/repo/x86_64/cachyos/cachyos-settings-3-1-any.pkg.tar.zst"

        # Adiciona repositório ao pacman.conf
        sudo tee -a /etc/pacman.conf > /dev/null <<'EOF'

[cachyos]
Include = /etc/pacman.d/cachyos-mirrorlist
EOF
        sudo pacman -Sy
        info "Repositório CachyOS adicionado"
    fi

    info "Instalando linux-cachyos..."
    pacman_install linux-cachyos linux-cachyos-headers
}

# ── Atualiza bootloader para exibir todos os kernels ─────────────────────────
_update_bootloader() {
    if has_cmd grub-mkconfig; then
        info "Regenerando GRUB para incluir novos kernels..."
        # os-prober detecta entradas extras; garante que está habilitado
        if ! grep -q '^GRUB_DISABLE_OS_PROBER=false' /etc/default/grub; then
            echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a /etc/default/grub > /dev/null
        fi
        sudo grub-mkconfig -o /boot/grub/grub.cfg
        success "GRUB atualizado — ambos os kernels aparecem no menu de boot."
        info "GRUB_DEFAULT=saved está ativo: o último kernel escolhido será lembrado."
    elif [ -d /boot/loader/entries ]; then
        warn "systemd-boot detectado. Crie entradas manualmente em /boot/loader/entries/:"
        warn "  Copie o arquivo de entrada existente e aponte para o novo kernel/initramfs."
    else
        warn "Bootloader não detectado. Adicione entradas para os novos kernels manualmente."
    fi
}

# ── DXVK ─────────────────────────────────────────────────────────────────────
_setup_dxvk() {
    if pacman -Qq dxvk-bin &>/dev/null; then
        info "DXVK já instalado"
        return
    fi
    info "Instalando DXVK e VKD3D-Proton via AUR..."
    aur_install dxvk-bin vkd3d-proton-bin
}

# ── Proton GE ─────────────────────────────────────────────────────────────────
_setup_proton_ge() {
    if pacman -Qq proton-ge-custom-bin &>/dev/null; then
        info "Proton-GE já instalado"
        return
    fi
    info "Instalando Proton-GE via AUR..."
    aur_install proton-ge-custom-bin
}

# ── gamemode ──────────────────────────────────────────────────────────────────
_setup_gamemode() {
    if ! has_cmd gamemoded; then
        return
    fi
    if systemctl --user is-enabled gamemoded &>/dev/null; then
        info "gamemode já habilitado"
        return
    fi
    info "Habilitando gamemode..."
    systemctl --user enable --now gamemoded 2>/dev/null || true
}

# ── Encontra o binário wine do Proton-GE mais recente ────────────────────────
_proton_wine() {
    # Proton-GE instala em /usr/share/steam/compatibilitytools.d/GE-Proton*/
    local proton_dir
    proton_dir=$(ls -d /usr/share/steam/compatibilitytools.d/GE-Proton* 2>/dev/null \
                 | sort -V | tail -1)

    # Fallback: diretório do usuário (instalação manual / protonup-qt)
    if [ -z "$proton_dir" ]; then
        proton_dir=$(ls -d "$HOME/.steam/root/compatibilitytools.d/GE-Proton"* 2>/dev/null \
                     | sort -V | tail -1)
    fi

    if [ -z "$proton_dir" ]; then
        error "Proton-GE não encontrado. Instale proton-ge-custom-bin antes."
        return 1
    fi

    echo "$proton_dir/files/bin/wine64"
}

# ── Wine prefix para WC3 / Battle.net / W3Champions ─────────────────────────
_setup_wc3_prefix() {
    local prefix="$HOME/Faugus/battlenet"
    local sentinel="$prefix/.wc3champions_installed"

    if [ -f "$sentinel" ]; then
        info "Prefix WC3/Battle.net/W3Champions já configurado — pulando"
        return
    fi

    local wine_bin
    wine_bin=$(_proton_wine) || return 1
    info "Usando Proton-GE: $(dirname "$(dirname "$wine_bin")")"

    # Inicializa o prefix
    if [ ! -d "$prefix" ]; then
        info "Inicializando Wine prefix em $prefix..."
        mkdir -p "$prefix"
        WINEPREFIX="$prefix" "$wine_bin" wineboot --init 2>/dev/null
    fi

    local dl="$HOME/Downloads"
    mkdir -p "$dl"

    # ── 1. WebView2 ────────────────────────────────────────────────────────
    step "Instalando Microsoft Edge WebView2"
    local webview_exe="$dl/MicrosoftEdgeWebView2RuntimeInstallerX64.exe"
    if [ ! -f "$webview_exe" ]; then
        info "Baixando WebView2..."
        curl -L "https://go.microsoft.com/fwlink/p/?LinkId=2124701" -o "$webview_exe"
    fi
    WINEPREFIX="$prefix" "$wine_bin" "$webview_exe" 2>/dev/null || true

    echo -en "${YELLOW}  Pressione Enter após concluir a instalação do WebView2 (ou 'q' para abortar): ${NC}"
    read -r response
    [ "$response" = "q" ] || [ "$response" = "Q" ] && { warn "Setup WC3 abortado."; return 1; }

    # Aplica registry fix para msedgewebview2
    info "Aplicando registry fix para msedgewebview2..."
    local reg_file
    reg_file=$(mktemp /tmp/wine_reg_XXXXXX.reg)
    cat > "$reg_file" <<'EOF'
Windows Registry Editor Version 5.00

[HKEY_CURRENT_USER\Software\Wine\AppDefaults\msedgewebview2.exe]
"Version"="win7"
EOF
    WINEPREFIX="$prefix" "$wine_bin" regedit /S "$reg_file" 2>/dev/null || true
    rm -f "$reg_file"

    # ── 2. Battle.net ──────────────────────────────────────────────────────
    step "Instalando Battle.net"
    local bnet_exe="$dl/Battle.net-Setup.exe"
    if [ ! -f "$bnet_exe" ]; then
        info "Baixando Battle.net Setup..."
        curl -L "https://downloader.battle.net/download/getInstaller?os=win&installer=Battle.net-Setup.exe" \
            -o "$bnet_exe"
    fi
    WINEPREFIX="$prefix" "$wine_bin" "$bnet_exe" 2>/dev/null || true

    echo -en "${YELLOW}  Pressione Enter após instalar o Battle.net E baixar o WC3 (ou 'q' para abortar): ${NC}"
    read -r response
    [ "$response" = "q" ] || [ "$response" = "Q" ] && { warn "Setup WC3 abortado."; return 1; }

    # ── 3. W3Champions ─────────────────────────────────────────────────────
    step "Instalando W3Champions"
    local w3c_msi="$dl/W3Champions_latest_x64_en-US.msi"
    if [ ! -f "$w3c_msi" ]; then
        info "Baixando W3Champions..."
        curl -L "https://update-service.w3champions.com/api/launcher-e" -o "$w3c_msi"
    fi
    WINEPREFIX="$prefix" "$wine_bin" "$w3c_msi" 2>/dev/null || true

    echo -en "${YELLOW}  Pressione Enter após concluir a instalação do W3Champions (ou 'q' para abortar): ${NC}"
    read -r response
    [ "$response" = "q" ] || [ "$response" = "Q" ] && { warn "Instalação do W3Champions abortada."; return 1; }

    # Marca como concluído para não rodar novamente
    touch "$sentinel"
    success "WC3 / Battle.net / W3Champions instalados no prefix $prefix"
}

# ── sysctl tweaks ─────────────────────────────────────────────────────────────
_setup_sysctl_tweaks() {
    local sysctl_file="/etc/sysctl.d/99-gaming.conf"
    if [ -f "$sysctl_file" ]; then
        info "Tweaks de kernel já aplicados"
        return
    fi
    info "Aplicando tweaks de kernel para gaming..."
    sudo tee "$sysctl_file" > /dev/null <<'EOF'
# Gaming / latência
vm.swappiness=10
kernel.sched_autogroup_enabled=1
vm.dirty_ratio=10
vm.dirty_background_ratio=5
EOF
    sudo sysctl --system
}

setup_gaming
