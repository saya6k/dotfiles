#!/bin/bash

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Replace $2 with a symlink to $1, moving any real file already there to .bak
# so a first run on an existing machine never destroys hand-written config.
link() {
    local src="$1" dest="$2"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        mv "$dest" "$dest.bak"
        echo -e "${YELLOW}Backed up $dest -> $dest.bak${NC}"
    fi
    ln -sfn "$src" "$dest"
}

# Back up real skill directories outside skills/ (to skills.bak/<name>) so
# <name>.bak/SKILL.md is never picked up as a duplicate skill during discovery.
link_skill() {
    local src="$1" skills_dir="$2" name="$3"
    local dest="$skills_dir/$name" bak_dir="${skills_dir}.bak"
    if [ -e "$dest" ] && [ ! -L "$dest" ]; then
        mkdir -p "$bak_dir"
        rm -rf "${bak_dir:?}/$name"
        mv "$dest" "$bak_dir/$name"
        echo -e "${YELLOW}Backed up $dest -> $bak_dir/$name${NC}"
    fi
    ln -sfn "$src" "$dest"
}

echo -e "${GREEN}Starting dotfiles installation...${NC}"

# Git identity stays out of the repo. Carry it over from an existing ~/.gitconfig
# on first run, otherwise leave a template to fill in.
if [ ! -f ~/.gitconfig.local ]; then
    echo
    echo "** Creating ~/.gitconfig.local"
    git_name=$(git config --file ~/.gitconfig user.name 2>/dev/null || true)
    git_email=$(git config --file ~/.gitconfig user.email 2>/dev/null || true)
    printf '[user]\n\tname = %s\n\temail = %s\n' "$git_name" "$git_email" > ~/.gitconfig.local
    if [ -z "$git_name" ] || [ -z "$git_email" ]; then
        echo -e "${YELLOW}Fill in user.name / user.email in ~/.gitconfig.local${NC}"
    fi
fi

# Git
link "$DOTFILES_DIR/config/.gitconfig" ~/.gitconfig
link "$DOTFILES_DIR/config/.gitignore" ~/.gitignore

# Run platform-specific installer
if [[ "$OSTYPE" == "darwin"* ]]; then
    # Before install-macos.sh so brew bundle already reads it
    mkdir -p ~/.homebrew
    link "$DOTFILES_DIR/config/homebrew/brew.env" ~/.homebrew/brew.env
    source "$DOTFILES_DIR/install-macos.sh"
else
    source "$DOTFILES_DIR/install-linux.sh"
fi

# Oh My Zsh (leave an existing install and its customizations alone)
if [ ! -d ~/.oh-my-zsh ]; then
    echo
    echo "** Installing Oh My Zsh"
    CHSH=no RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
fi

# Zed
mkdir -p ~/.config/zed
link "$DOTFILES_DIR/config/zed/settings.json" ~/.config/zed/settings.json
link "$DOTFILES_DIR/config/zed/keymap.json" ~/.config/zed/keymap.json

# ZSH
link "$DOTFILES_DIR/config/.zshrc" ~/.zshrc

# Machine-specific zsh config
echo
echo "** Linking .zshrc-local"
if [[ "$OSTYPE" == "darwin"* ]]; then
    link "$DOTFILES_DIR/config/.zshrc-local.macos" ~/.zshrc-local
else
    link "$DOTFILES_DIR/config/.zshrc-local.linux" ~/.zshrc-local
fi

# uv
echo
echo "** Installing uv"
# .zshrc already puts ~/.local/bin on PATH; without this the installer appends
# a line to the symlinked ~/.zshrc, i.e. to config/.zshrc in this repo.
curl -LsSf https://astral.sh/uv/install.sh | UV_NO_MODIFY_PATH=1 sh

# memo (Apple Notes CLI for the apple-notes skill). The Homebrew formula builds
# from source and fails with an older CLT on newer macOS, so install via uv.
if [[ "$OSTYPE" == "darwin"* ]] && [ ! -x ~/.local/bin/memo ]; then
    echo
    echo "** Installing memo"
    ~/.local/bin/uv tool install git+https://github.com/antoniorodr/memo.git
fi

# hab (Home Assistant Builder CLI). Only fetched when missing: it updates
# itself in place with `hab update`.
if [ ! -x ~/.local/bin/hab ]; then
    echo
    echo "** Installing hab"
    case "$(uname -m)" in
        arm64|aarch64) hab_arch=arm64 ;;
        *) hab_arch=amd64 ;;
    esac
    hab_os=$(uname -s | tr '[:upper:]' '[:lower:]')
    mkdir -p ~/.local/bin
    curl -fsSL -o ~/.local/bin/hab \
        "https://github.com/balloob/home-assistant-build-cli/releases/latest/download/hab-$hab_os-$hab_arch"
    chmod +x ~/.local/bin/hab
fi

# AI agent config (~/.agents is the shared source of truth; Claude Code and
# Antigravity global entry points link to ~/.agents rather than duplicating paths)
echo
echo "** Setting up AI agent config"
mkdir -p ~/.agents/skills ~/.claude ~/.gemini
link "$DOTFILES_DIR/config/agents/AGENTS.md" ~/.agents/AGENTS.md
link ~/.agents/AGENTS.md ~/.claude/CLAUDE.md
link ~/.agents/AGENTS.md ~/.gemini/AGENTS.md
link ~/.agents/skills ~/.claude/skills

for skill_dir in "$DOTFILES_DIR"/config/agents/skills/*/; do
    skill=$(basename "$skill_dir")
    link_skill "${skill_dir%/}" ~/.agents/skills "$skill"
done

mkdir -p ~/.local/bin
link "$DOTFILES_DIR/config/local/bin/agy-git-ro" ~/.local/bin/agy-git-ro

# Agent settings files are also written by the agents themselves (/config,
# /model, plugin installs, trusted workspaces) and hold machine-only keys, so
# merge the shared keys from the repo copy ($1) into the live file ($2) instead
# of linking: repo values win, lists only gain missing items, other keys are
# left alone.
merge_settings() {
python3 - "$1" "$2" <<'EOF'
import json, os, sys

def merge(dst, src):
    for key, value in src.items():
        if isinstance(value, dict) and isinstance(dst.get(key), dict):
            merge(dst[key], value)
        elif isinstance(value, list) and isinstance(dst.get(key), list):
            dst[key] += [item for item in value if item not in dst[key]]
        else:
            dst[key] = value

path = sys.argv[2]
current = json.load(open(path)) if os.path.exists(path) else {}
merged = json.loads(json.dumps(current))
merge(merged, json.load(open(sys.argv[1])))
if merged != current:
    with open(path, "w") as f:
        json.dump(merged, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("Updated " + path)
EOF
}

# Claude Code
mkdir -p ~/.claude/hooks
link "$DOTFILES_DIR/config/claude/hooks/korean-guard.py" ~/.claude/hooks/korean-guard.py
merge_settings "$DOTFILES_DIR/config/claude/settings.json" ~/.claude/settings.json

# Antigravity CLI: always allow the agy-fast MCP tools
mkdir -p ~/.gemini/antigravity-cli
merge_settings "$DOTFILES_DIR/config/antigravity/settings.json" ~/.gemini/antigravity-cli/settings.json

# Obscura headless browser MCP server (macOS only: it comes from the Brewfile).
# `claude mcp add` fails on an existing name, `agy mcp add` updates in place.
if command -v obscura >/dev/null 2>&1; then
    echo
    echo "** Registering Obscura MCP server"
    if command -v claude >/dev/null 2>&1 && ! claude mcp get obscura >/dev/null 2>&1; then
        claude mcp add -s user obscura -- obscura mcp
    fi
    if command -v agy >/dev/null 2>&1; then
        agy mcp add obscura obscura mcp
    fi
fi

echo
echo -e "${GREEN}** Done${NC}"
