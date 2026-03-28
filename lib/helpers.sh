#!/usr/bin/env bash
# helpers.sh — Funções utilitárias compartilhadas entre módulos

set -euo pipefail

# Cores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC} $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
error()   { echo -e "${RED}[ERROR]${NC} $*" >&2; }
step()    { echo -e "\n${CYAN}==> $*${NC}"; }

# Detecta distro e exporta DISTRO=arch|ubuntu
detect_distro() {
    if [ ! -f /etc/os-release ]; then
        error "Não foi possível detectar a distro (/etc/os-release não encontrado)."
        exit 1
    fi

    . /etc/os-release

    # Checa ID e ID_LIKE juntos (ex: manjaro tem ID=manjaro ID_LIKE=arch)
    local all_ids="${ID} ${ID_LIKE:-}"

    case "$all_ids" in
        *arch*)
            DISTRO="arch"
            ;;
        *ubuntu*|*debian*)
            DISTRO="ubuntu"
            ;;
        *)
            error "Distro '$ID' (ID_LIKE='${ID_LIKE:-}') não suportada."
            error "Suportadas: qualquer distro Arch-based ou Ubuntu/Debian-based."
            exit 1
            ;;
    esac

    export DISTRO
    info "Distro detectada: $DISTRO ($ID${ID_LIKE:+ — like: $ID_LIKE})"
}

# Verifica se um comando existe
has_cmd() {
    command -v "$1" &>/dev/null
}

# Instala pacotes via pacman
pacman_install() {
    [ $# -eq 0 ] && return
    info "Instalando via pacman: $*"
    sudo pacman -S --needed --noconfirm "$@"
}

# Instala pacotes via AUR helper (yay ou paru)
aur_install() {
    [ $# -eq 0 ] && return
    local aur_helper=""
    if has_cmd paru; then
        aur_helper="paru"
    elif has_cmd yay; then
        aur_helper="yay"
    else
        warn "Nenhum AUR helper encontrado. Instalando yay..."
        install_yay
        aur_helper="yay"
    fi
    info "Instalando via $aur_helper: $*"
    "$aur_helper" -S --needed --noconfirm "$@"
}

install_yay() {
    local tmp
    tmp=$(mktemp -d)
    git clone https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
    rm -rf "$tmp"
}

# Instala pacotes via apt
apt_install() {
    [ $# -eq 0 ] && return
    info "Instalando via apt: $*"
    sudo apt-get install -y "$@"
}

# Lê um arquivo de pacotes simples (ignora linhas vazias e comentários #)
read_pkg_list() {
    local file="$1"
    [ -f "$file" ] || return
    grep -v '^\s*#' "$file" | grep -v '^\s*$' | tr '\n' ' '
}

# Parseia packages.txt unificado e retorna lista de pacotes para a distro atual
# Formato: pacote | nome-arch | nome-ubuntu
#   - sem pipe = mesmo nome nas duas
#   - "-" = pular nessa distro
parse_packages() {
    local file="$1"
    local distro="${DISTRO:?detect_distro must run first}"
    local pkgs=()

    while IFS= read -r line; do
        # Remove comentários inline e espaços
        line="${line%%#*}"
        line="$(echo "$line" | xargs)"
        [ -z "$line" ] && continue

        if [[ "$line" == *"|"* ]]; then
            # Formato: nome | arch | ubuntu
            IFS='|' read -r _name arch_pkg ubuntu_pkg <<< "$line"
            arch_pkg="$(echo "$arch_pkg" | xargs)"
            ubuntu_pkg="$(echo "$ubuntu_pkg" | xargs)"

            if [ "$distro" = "arch" ]; then
                [ "$arch_pkg" != "-" ] && [ -n "$arch_pkg" ] && pkgs+=("$arch_pkg")
            else
                [ "$ubuntu_pkg" != "-" ] && [ -n "$ubuntu_pkg" ] && pkgs+=("$ubuntu_pkg")
            fi
        else
            pkgs+=("$line")
        fi
    done < "$file"

    echo "${pkgs[*]}"
}

# Resolve o diretório base do setup (funciona com curl e execução local)
resolve_setup_dir() {
    if [ -n "${SETUP_DIR:-}" ]; then
        echo "$SETUP_DIR"
    else
        echo "$(cd "$(dirname "${BASH_SOURCE[1]:-$0}")/.." && pwd)"
    fi
}

# Pergunta sim/não
confirm() {
    local prompt="${1:-Continuar?}"
    echo -en "${YELLOW}${prompt} [Y/n]${NC} "
    read -r reply
    [[ -z "$reply" || "$reply" =~ ^[Yy] ]]
}
