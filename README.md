# setup-env

Dev environment setup para Arch-based e Ubuntu-based Linux.

Instala pacotes, dotfiles, shell, Neovim, ferramentas de dev, gaming (Wine/WC3) e vault do Obsidian.

## Uso

### Via curl (fresh install)

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/sektant1/arch-dotfiles/master/setup-env/setup-env.sh)
```

### Local

```bash
git clone git@github.com:sektant1/arch-dotfiles.git
cd arch-dotfiles/setup-env
chmod +x setup-env.sh
./setup-env.sh
```

### Opções

```bash
# Rodar sem confirmação
./setup-env.sh -y

# Rodar módulos específicos
./setup-env.sh 01-packages 04-neovim

# Pular um módulo
./setup-env.sh --skip=06-gaming
```

### Dotfiles não-interativo

Para usar em scripts ou CI, defina `DOTFILES_CHOICE` antes de rodar:

```bash
# Seus dotfiles (bare repo)
DOTFILES_CHOICE=1 ./setup-env.sh

# ML4W
DOTFILES_CHOICE=2 ./setup-env.sh

# Pular
DOTFILES_CHOICE=skip ./setup-env.sh
```

## Módulos

| Módulo | O que faz |
|--------|-----------|
| `00-arch-base` | Configuração inicial do Arch: usuário, sudo, locale, timezone, hostname, pacman, WiFi, Bluetooth, GRUB |
| `01-packages` | Instala pacotes do sistema via pacman/apt + AUR |
| `02-dotfiles` | Dotfiles interativo: seus (bare repo) ou ML4W |
| `03-shell` | Configura Zsh + Powerlevel10k como shell padrão |
| `04-neovim` | Builda Neovim nightly from source + NvChad |
| `05-dev-tools` | pyenv, bun, TypeScript, prettier, eslint |
| `06-gaming` | Wine, kernel zen, DXVK, Proton-GE, gamemode, tweaks para Intel UHD 620 |
| `07-obsidian` | Clona vault privado e instala Obsidian |

## Adicionando/removendo pacotes

Edite `packages/packages.txt`. Formato:

```
# mesmo nome nas duas distros
tmux

# nomes diferentes por distro: descrição | arch | ubuntu
ninja | ninja | ninja-build

# só Arch
hyprland | hyprland | -

# só Ubuntu
build-essential | - | build-essential
```

Pacotes AUR (Arch only) ficam em `packages/aur.txt`, um por linha.

## Pré-requisitos

- Chave SSH configurada no GitHub (para clonar dotfiles e vault privado do Obsidian)
- `sudo` disponível para o usuário atual
