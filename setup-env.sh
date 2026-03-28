#!/usr/bin/env bash
# setup-env.sh — Dev environment setup: Arch / Ubuntu
#
# Uso local:
#   chmod +x setup-env.sh && ./setup-env.sh [módulos...]
#
# Uso via curl:
#   bash <(curl -fsSL https://raw.githubusercontent.com/sektant1/arch-dotfiles/master/setup-env/setup-env.sh)
#
# Módulos:
#   01-packages   Instala pacotes do sistema
#   02-dotfiles   Aplica bare repo de dotfiles
#   03-shell      Zsh + Powerlevel10k
#   04-neovim     Neovim via bob + NvChad
#   05-dev-tools  pyenv, bun, TypeScript
#   06-gaming     Wine, kernel zen, Intel UHD 620, gamemode
#   07-obsidian   Vault privado do Obsidian
#
# Para rodar módulos específicos:
#   ./setup-env.sh 01-packages 03-shell

set -euo pipefail

# ── SETUP_DIR ──────────────────────────────────────────────────────
if [ -n "${BASH_SOURCE[0]:-}" ] && [ "${BASH_SOURCE[0]}" != "bash" ]; then
    SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else
    # Executando via curl — baixa os arquivos em um dir temporário
    SETUP_DIR="$(mktemp -d)"
    CURL_MODE=true
    _cleanup() { rm -rf "$SETUP_DIR"; }
    trap _cleanup EXIT
    _download_files
fi
export SETUP_DIR

source "$SETUP_DIR/lib/helpers.sh"

# ── Download em modo curl ──────────────────────────────────────────────────
RAW_BASE="https://raw.githubusercontent.com/sektant1/arch-dotfiles/master/setup-env"

_download_files() {
    info "Baixando arquivos do setup..."
    local dirs=(lib modules packages)
    for d in "${dirs[@]}"; do
        mkdir -p "$SETUP_DIR/$d"
    done

    # helpers
    curl -fsSL "$RAW_BASE/lib/helpers.sh" -o "$SETUP_DIR/lib/helpers.sh"

    # módulos
    local mods=(00-arch-base 01-packages 02-dotfiles 03-shell 04-neovim 05-dev-tools 06-gaming 07-obsidian)
    for m in "${mods[@]}"; do
        curl -fsSL "$RAW_BASE/modules/${m}.sh" -o "$SETUP_DIR/modules/${m}.sh"
        chmod +x "$SETUP_DIR/modules/${m}.sh"
    done

    # listas de pacotes
    curl -fsSL "$RAW_BASE/packages/packages.txt" -o "$SETUP_DIR/packages/packages.txt"
    curl -fsSL "$RAW_BASE/packages/aur.txt"      -o "$SETUP_DIR/packages/aur.txt"
}

# ── Módulos disponíveis ────────────────────────────────────────────────────
ALL_MODULES=(
    00-arch-base
    01-packages
    02-dotfiles
    03-shell
    04-neovim
    05-dev-tools
    06-gaming
    07-obsidian
)

# ── Parse de argumentos ────────────────────────────────────────────────────
SELECTED_MODULES=()
SKIP_CONFIRM=false

for arg in "$@"; do
    case "$arg" in
        -y|--yes)     SKIP_CONFIRM=true ;;
        --skip=*)     SKIP_MODULES+=("${arg#--skip=}") ;;
        -*)           echo "Opção desconhecida: $arg"; exit 1 ;;
        *)            SELECTED_MODULES+=("$arg") ;;
    esac
done

[ ${#SELECTED_MODULES[@]} -eq 0 ] && SELECTED_MODULES=("${ALL_MODULES[@]}")

# ── Banner ─────────────────────────────────────────────────────────────────
echo -e "\n\033[0;36m╔══════════════════════════════════════╗"
echo    "║       dev environment setup          ║"
echo -e "╚══════════════════════════════════════╝\033[0m\n"

detect_distro

echo ""
info "Módulos selecionados:"
for m in "${SELECTED_MODULES[@]}"; do
    echo "   • $m"
done

if [ "$SKIP_CONFIRM" = false ]; then
    echo ""
    confirm "Iniciar setup?" || { info "Abortado."; exit 0; }
fi

# ── Verificações iniciais ──────────────────────────────────────────────────
if ! has_cmd git; then
    warn "git não encontrado — instalando..."
    if [ "$DISTRO" = "arch" ]; then
        sudo pacman -S --needed --noconfirm git
    else
        sudo apt-get update && sudo apt-get install -y git
    fi
fi

if ! has_cmd ssh-add; then
    warn "SSH não encontrado. Alguns módulos (dotfiles, obsidian) precisam de chave SSH configurada."
fi

# ── Executa módulos ────────────────────────────────────────────────────────
FAILED=()

for module in "${SELECTED_MODULES[@]}"; do
    module_file="$SETUP_DIR/modules/${module}.sh"

    # Suporte a passar só o número: "01" ou nome completo "01-packages"
    if [ ! -f "$module_file" ]; then
        for f in "$SETUP_DIR/modules/${module}"*.sh; do
            [ -f "$f" ] && module_file="$f" && break
        done
    fi

    if [ ! -f "$module_file" ]; then
        error "Módulo não encontrado: $module"
        FAILED+=("$module (não encontrado)")
        continue
    fi

    echo ""
    info "▶ Executando módulo: $(basename "$module_file" .sh)"
    if bash "$module_file"; then
        success "✓ $(basename "$module_file" .sh)"
    else
        error "✗ $(basename "$module_file" .sh) falhou"
        FAILED+=("$module")
    fi
done

# ── Sumário ────────────────────────────────────────────────────────────────
echo ""
echo -e "\033[0;36m══════════════════════════════════════\033[0m"
if [ ${#FAILED[@]} -eq 0 ]; then
    echo -e "\033[0;32m  Setup concluído com sucesso!\033[0m"
else
    echo -e "\033[1;33m  Setup concluído com erros nos módulos:\033[0m"
    for f in "${FAILED[@]}"; do
        echo "    • $f"
    done
fi
echo -e "\033[0;36m══════════════════════════════════════\033[0m\n"
warn "Reinicie o terminal (ou o sistema se instalou o kernel zen) para aplicar todas as mudanças."
