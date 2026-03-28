#!/usr/bin/env bash
# 00-arch-base.sh — Configuração inicial do Arch Linux
#   Cada seção verifica se já está configurada antes de agir (idempotente).

set -euo pipefail
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SETUP_DIR/lib/helpers.sh"

# ── Configurações — edite aqui ───────────────────────────────────────────────
NEW_USER="sektant1"
HOSTNAME="archbox"
TIMEZONE="America/Sao_Paulo"
LOCALE="pt_BR.UTF-8"
LOCALE_FALLBACK="en_US.UTF-8"
KEYMAP="br-abnt2"
# ────────────────────────────────────────────────────────────────────────────

setup_arch_base() {
    step "Configuração base do Arch Linux"

    if [ "$DISTRO" != "arch" ]; then
        warn "Módulo 00-arch-base é exclusivo para Arch. Pulando."
        return 0
    fi

    _setup_locale
    _setup_timezone
    _setup_hostname
    _setup_user
    _setup_sudo
    _setup_pacman
    _setup_network
    _setup_bluetooth
    _setup_grub
    _setup_services

    success "Configuração base do Arch concluída"
}

# ── Locale ───────────────────────────────────────────────────────────────────
_setup_locale() {
    local already=true

    # Checa locale.conf
    grep -q "LANG=${LOCALE}" /etc/locale.conf 2>/dev/null || already=false
    # Checa vconsole
    grep -q "KEYMAP=${KEYMAP}" /etc/vconsole.conf 2>/dev/null || already=false
    # Checa se locale está gerado
    locale -a 2>/dev/null | grep -qi "$(echo "$LOCALE" | sed 's/UTF-8/utf8/')" || already=false

    if [ "$already" = true ]; then
        info "Locale já configurado ($LOCALE, $KEYMAP) — pulando"
        return
    fi

    step "Configurando locale"

    sudo sed -i "s/^#\(${LOCALE} \)/\1/"         /etc/locale.gen
    sudo sed -i "s/^#\(${LOCALE_FALLBACK} \)/\1/" /etc/locale.gen
    sudo locale-gen

    sudo tee /etc/locale.conf > /dev/null <<EOF
LANG=${LOCALE}
LC_ALL=${LOCALE}
EOF

    sudo tee /etc/vconsole.conf > /dev/null <<EOF
KEYMAP=${KEYMAP}
EOF

    info "Locale: $LOCALE | Keymap: $KEYMAP"
}

# ── Timezone ─────────────────────────────────────────────────────────────────
_setup_timezone() {
    local current_tz=""
    current_tz=$(timedatectl show --property=Timezone --value 2>/dev/null || \
                 readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||')

    if [ "$current_tz" = "$TIMEZONE" ]; then
        info "Timezone já configurado ($TIMEZONE) — pulando"
        return
    fi

    step "Configurando timezone"
    sudo ln -sf "/usr/share/zoneinfo/${TIMEZONE}" /etc/localtime
    sudo hwclock --systohc
    info "Timezone: $TIMEZONE"
}

# ── Hostname ──────────────────────────────────────────────────────────────────
_setup_hostname() {
    local current
    current=$(hostname 2>/dev/null || echo "")

    if [ "$current" = "$HOSTNAME" ]; then
        info "Hostname já é '$HOSTNAME' — pulando"
        return
    fi

    step "Configurando hostname"
    echo -en "${YELLOW}  Hostname atual: '$current'. Usar '$HOSTNAME'? [Y/n]${NC} "
    read -r reply
    if [[ -z "$reply" || "$reply" =~ ^[Yy] ]]; then
        echo "$HOSTNAME" | sudo tee /etc/hostname > /dev/null
        sudo hostnamectl set-hostname "$HOSTNAME"

        if ! grep -q "127.0.1.1" /etc/hosts; then
            printf '\n127.0.1.1   %s.localdomain %s\n' "$HOSTNAME" "$HOSTNAME" \
                | sudo tee -a /etc/hosts > /dev/null
        fi
        info "Hostname configurado: $HOSTNAME"
    else
        info "Hostname mantido: $current"
    fi
}

# ── Usuário ───────────────────────────────────────────────────────────────────
_setup_user() {
    if id "$NEW_USER" &>/dev/null; then
        info "Usuário '$NEW_USER' já existe — pulando"
        return
    fi

    step "Criando usuário '$NEW_USER'"
    sudo useradd -m -G wheel,audio,video,storage,optical,network,input \
        -s /bin/zsh "$NEW_USER"

    info "Defina a senha para '$NEW_USER':"
    sudo passwd "$NEW_USER"
}

# ── Sudo ──────────────────────────────────────────────────────────────────────
_setup_sudo() {
    if sudo grep -q '^%wheel ALL=(ALL:ALL) ALL' /etc/sudoers; then
        info "Sudo para wheel já configurado — pulando"
        return
    fi

    step "Habilitando sudo para grupo wheel"
    sudo sed -i 's/^# \(%wheel ALL=(ALL:ALL) ALL\)/\1/' /etc/sudoers
    info "Grupo wheel habilitado no sudo"
}

# ── Pacman ────────────────────────────────────────────────────────────────────
_setup_pacman() {
    local conf="/etc/pacman.conf"
    local changed=false

    # Verifica se todas as opções já estão aplicadas
    grep -q '^Color'              "$conf" || changed=true
    grep -q '^VerbosePkgLists'   "$conf" || changed=true
    grep -q '^ILoveCandy'        "$conf" || changed=true
    grep -q '^ParallelDownloads' "$conf" || changed=true
    grep -q '^\[multilib\]'      "$conf" || changed=true

    if [ "$changed" = false ]; then
        info "pacman já configurado — pulando"
        return
    fi

    step "Configurando pacman"

    grep -q '^Color'            "$conf" || sudo sed -i 's/^#Color/Color/'                       "$conf"
    grep -q '^VerbosePkgLists'  "$conf" || sudo sed -i 's/^#VerbosePkgLists/VerbosePkgLists/'   "$conf"
    grep -q '^ILoveCandy'       "$conf" || sudo sed -i '/^Color/a ILoveCandy'                   "$conf"
    grep -q '^ParallelDownloads' "$conf" || sudo sed -i 's/^#ParallelDownloads.*/ParallelDownloads = 10/' "$conf"

    if ! grep -q '^\[multilib\]' "$conf"; then
        sudo sed -i '/^#\[multilib\]/{N; s/#\[multilib\]\n#Include/[multilib]\nInclude/}' "$conf"
        info "Repositório multilib habilitado"
    fi

    sudo pacman -Sy
    info "pacman configurado"
}

# ── Network / WiFi ────────────────────────────────────────────────────────────
_setup_network() {
    local nm_active
    nm_active=$(systemctl is-active NetworkManager 2>/dev/null || echo "inactive")
    local nm_enabled
    nm_enabled=$(systemctl is-enabled NetworkManager 2>/dev/null || echo "disabled")

    if [ "$nm_active" = "active" ] && [ "$nm_enabled" = "enabled" ]; then
        info "NetworkManager já está ativo e habilitado — pulando"
        return
    fi

    step "Configurando rede (NetworkManager)"

    pacman -Qq networkmanager &>/dev/null || pacman_install networkmanager

    sudo systemctl enable --now NetworkManager

    for svc in systemd-networkd iwd wpa_supplicant; do
        if systemctl is-enabled "$svc" &>/dev/null; then
            sudo systemctl disable --now "$svc" 2>/dev/null || true
            info "Desativado: $svc (conflita com NetworkManager)"
        fi
    done

    info "NetworkManager ativo — use 'nmtui' para conectar ao WiFi"
}

# ── Bluetooth ─────────────────────────────────────────────────────────────────
_setup_bluetooth() {
    local bt_active
    bt_active=$(systemctl is-active bluetooth 2>/dev/null || echo "inactive")
    local bt_enabled
    bt_enabled=$(systemctl is-enabled bluetooth 2>/dev/null || echo "disabled")
    local bt_conf="/etc/bluetooth/main.conf"
    local auto_ok=false
    grep -q '^AutoEnable=true' "$bt_conf" 2>/dev/null && auto_ok=true

    if [ "$bt_active" = "active" ] && [ "$bt_enabled" = "enabled" ] && [ "$auto_ok" = true ]; then
        info "Bluetooth já configurado — pulando"
        return
    fi

    step "Configurando Bluetooth"

    pacman -Qq bluez &>/dev/null || pacman_install bluez bluez-utils

    [ "$bt_enabled" = "enabled" ] || sudo systemctl enable --now bluetooth

    if [ -f "$bt_conf" ] && ! grep -q '^AutoEnable=true' "$bt_conf"; then
        # Substitui independente de estar comentado ou com valor false
        if grep -q 'AutoEnable' "$bt_conf"; then
            sudo sed -i 's/^#\?AutoEnable=.*/AutoEnable=true/' "$bt_conf"
        else
            sudo sed -i '/\[Policy\]/a AutoEnable=true' "$bt_conf"
        fi
        info "Bluetooth AutoEnable ativado"
    fi

    info "Bluetooth ativo"
}

# ── GRUB ──────────────────────────────────────────────────────────────────────
_setup_grub() {
    if ! has_cmd grub-mkconfig; then
        info "GRUB não encontrado (talvez use systemd-boot) — pulando"
        return
    fi

    local grub_conf="/etc/default/grub"
    local changed=false

    grep -q '^GRUB_TIMEOUT=3'            "$grub_conf" || changed=true
    grep -q '^GRUB_SAVEDEFAULT=true'     "$grub_conf" || changed=true
    grep -q 'intel_iommu'               "$grub_conf" || changed=true
    grep -q '^GRUB_DISABLE_OS_PROBER=false' "$grub_conf" || changed=true

    # grub-install: só precisa rodar se o bootloader nunca foi instalado
    local grub_installed=true
    [ -f /boot/grub/grub.cfg ] || grub_installed=false

    if [ "$changed" = false ] && [ "$grub_installed" = true ]; then
        info "GRUB já configurado — pulando"
        return
    fi

    step "Configurando GRUB"

    grep -q '^GRUB_TIMEOUT=3' "$grub_conf" || \
        sudo sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' "$grub_conf"

    if ! grep -q '^GRUB_SAVEDEFAULT=true' "$grub_conf"; then
        sudo sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' "$grub_conf"
        echo 'GRUB_SAVEDEFAULT=true' | sudo tee -a "$grub_conf" > /dev/null
    fi

    if ! grep -q 'intel_iommu' "$grub_conf"; then
        local intel_params="intel_iommu=on i915.enable_guc=3 i915.enable_fbc=1"
        sudo sed -i "s/^GRUB_CMDLINE_LINUX_DEFAULT=\"\(.*\)\"/GRUB_CMDLINE_LINUX_DEFAULT=\"\1 ${intel_params}\"/" "$grub_conf"
        info "Parâmetros Intel adicionados ao kernel cmdline"
    fi

    grep -q '^GRUB_DISABLE_OS_PROBER=false' "$grub_conf" || \
        echo 'GRUB_DISABLE_OS_PROBER=false' | sudo tee -a "$grub_conf" > /dev/null

    if [ "$grub_installed" = false ]; then
        echo ""
        echo "  Tipo de instalação do GRUB:"
        echo "  1) UEFI  (mais comum em hardware moderno)"
        echo "  2) BIOS  (legacy)"
        echo -en "${YELLOW}  Escolha [1/2]:${NC} "
        read -r grub_type

        if [ "$grub_type" = "1" ]; then
            pacman -Qq efibootmgr &>/dev/null || pacman_install efibootmgr
            sudo grub-install --target=x86_64-efi \
                --efi-directory=/boot/efi \
                --bootloader-id=GRUB
        else
            local disk
            echo -en "${YELLOW}  Disco alvo (ex: /dev/sda):${NC} "
            read -r disk
            sudo grub-install --target=i386-pc "$disk"
        fi
    fi

    sudo grub-mkconfig -o /boot/grub/grub.cfg
    success "GRUB configurado"
}

# ── Serviços essenciais ────────────────────────────────────────────────────────
_setup_services() {
    local services=(fstrim.timer systemd-timesyncd)
    local any=false

    for svc in "${services[@]}"; do
        if ! systemctl is-enabled "$svc" &>/dev/null; then
            any=true
            break
        fi
    done

    if [ "$any" = false ]; then
        info "Serviços essenciais já habilitados — pulando"
        return
    fi

    step "Habilitando serviços essenciais"
    for svc in "${services[@]}"; do
        if systemctl is-enabled "$svc" &>/dev/null; then
            info "Já ativo: $svc"
        else
            sudo systemctl enable --now "$svc" 2>/dev/null || true
            info "Ativado: $svc"
        fi
    done
}

setup_arch_base
