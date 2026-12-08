#!/bin/bash
# macOS-specific installation - sourced by install.sh

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Xcode command line tools (git, make, clang)
if ! xcode-select -p &> /dev/null; then
    echo -e "${YELLOW}Installing Xcode command line tools...${NC}"
    xcode-select --install
    echo -e "${YELLOW}Finish the installer dialog, then re-run install.sh${NC}"
    exit 1
fi

# Install Homebrew if not installed
if ! command -v brew &> /dev/null; then
    echo -e "${YELLOW}Homebrew not found. Installing Homebrew...${NC}"
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    eval "$(/opt/homebrew/bin/brew shellenv)"
else
    echo -e "${GREEN}Homebrew already installed${NC}"
fi

# Install Homebrew packages from Brewfile
echo -e "\n${GREEN}Installing Homebrew packages from Brewfile...${NC}"
brew bundle --file="$DOTFILES_DIR/Brewfile"

# Start menu bar utilities at login; skip apps that are already login items
login_items=$(osascript -e 'tell application "System Events" to get the name of every login item')
for app in "Caffeine" "Hidden Bar" "CodexBar"; do
    if [ -d "/Applications/$app.app" ] && ! grep -qF "$app" <<< "$login_items"; then
        osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"/Applications/$app.app\", hidden:false}" > /dev/null
        echo -e "${GREEN}Added $app to login items${NC}"
    fi
done

# macSandbox for Windows has no Homebrew cask, so install the latest release DMG.
# The app is only ad-hoc signed; curl does not set the quarantine flag, so
# Gatekeeper lets it launch. Updates are manual.
# The latest tag comes from the releases/latest redirect: the GitHub API hits
# the unauthenticated rate limit on shared CI runners.
if [ ! -d "/Applications/macSandbox for Windows.app" ]; then
    echo -e "\n${GREEN}Installing macSandbox for Windows...${NC}"
    tmp=$(mktemp -d)
    tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/yourtablecloth/macSandbox/releases/latest)
    tag=${tag##*/}
    curl -fsSL -o "$tmp/macSandbox.dmg" \
        "https://github.com/yourtablecloth/macSandbox/releases/download/$tag/macSandbox-for-Windows-${tag#v}.dmg"
    hdiutil attach -nobrowse -readonly -mountpoint "$tmp/mnt" "$tmp/macSandbox.dmg" > /dev/null
    ditto "$tmp/mnt/macSandbox for Windows.app" "/Applications/macSandbox for Windows.app"
    hdiutil detach "$tmp/mnt" -quiet
    rm -rf "$tmp"
fi

# agy-fast plugin for Antigravity. Its installer copies the runtime files to
# ~/.gemini/config/plugins/agy-fast and enables the plugin; later updates are
# manual (it only notifies). Needs Node, which nvm provides, so skip without it.
if [ ! -d ~/.gemini/config/plugins/agy-fast ]; then
    if command -v agy &> /dev/null && command -v node &> /dev/null; then
        echo -e "\n${GREEN}Installing agy-fast plugin for Antigravity...${NC}"
        tmp=$(mktemp -d)
        git clone --depth 1 https://github.com/INK-Q/agy-fast.git "$tmp/agy-fast"
        node "$tmp/agy-fast/scripts/install.mjs" install
        rm -rf "$tmp"
    else
        echo -e "\n${YELLOW}Skipping agy-fast: needs agy and node on PATH${NC}"
    fi
fi

# Claude Code
echo -e "\n${GREEN}Installing Claude Code...${NC}"
curl -fsSL https://claude.ai/install.sh | bash

# macOS system preferences are deliberately not run from here: they need sudo
# and change system state. Run ./macos-defaults.sh by hand when you want them.
echo -e "\n${YELLOW}Skipping macOS defaults. Run ./macos-defaults.sh separately.${NC}"
