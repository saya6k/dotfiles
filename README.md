# Dotfiles

Shell, git and AI agent config for my Mac, and setup scripts that run automatically in VS Code dev containers and GitHub Codespaces.

## Layout

```
Brewfile             Homebrew formulae, casks and Mac App Store apps
install.sh           Entry point: symlinks config/ into $HOME, then branches by OS
install-macos.sh     Homebrew + Brewfile + macSandbox + agy-fast + Claude Code
install-linux.sh     apt packages, GitHub CLI, nvm/Node, Claude Code
macos-defaults.sh    macOS system preferences (run by hand)
config/              The files that get symlinked into $HOME
test/                Docker check that install.sh works on a clean Linux box
```

## Setup on a Mac

```bash
git clone https://github.com/saya6k/dotfiles.git ~/Projects/dotfiles
~/Projects/dotfiles/install.sh
```

`install.sh` is safe to re-run. Any real file it is about to replace with a symlink
is moved to `<name>.bak` first, and an existing Oh My Zsh install is left alone.

### AI agent config

- `config/agents/AGENTS.md` is the one instruction file for every agent. `install.sh` links it to `~/.agents/AGENTS.md` as the source of truth, and points `~/.claude/CLAUDE.md` and `~/.gemini/AGENTS.md` at `~/.agents/AGENTS.md`.
- `config/agents/skills/` holds skills shared between Claude Code and Antigravity (`agy-delegate`, `translate`, `github-workflow`, `macos-containers`, `home-assistant`, `obscura`, `apple-notes`). Each skill is linked into `~/.agents/skills/` (which Antigravity discovers directly), and `~/.claude/skills` is linked to `~/.agents/skills` for Claude Code.
- `config/claude/settings.json` holds the Claude Code settings shared across machines. `install.sh` merges it into `~/.claude/settings.json` instead of linking, because Claude Code writes that file itself and it also holds machine-only keys such as `autoMode`. Keys in the repo file win on every run, lists only gain missing items, and every other key is left alone.
- `config/antigravity/settings.json` always allows the five agy-fast MCP tools in the Antigravity CLI. `install.sh` merges it into `~/.gemini/antigravity-cli/settings.json` the same way, so the model choice and `trustedWorkspaces` stay machine-local.
- On macOS, `install.sh` registers the [Obscura](https://obscura.sh) headless browser (from the `Brewfile`) as the user-scope MCP server `obscura` with `claude mcp add` and `agy mcp add`. The `obscura` skill tells agents when to use its MCP tools or its `fetch`/`scrape` CLI.
- `config/local/bin/agy-git-ro` is a read-only git wrapper (`status`, `diff`, `log`, `show`, `blame`) linked into `~/.local/bin/` so `agy -p` jobs can opt into git inspection via `--settings` without exposing unrestricted `git`.
- `config/claude/hooks/korean-guard.py` sends a reply back for a Korean rewrite when it comes out mostly in English. It is a Korean port of [claude-code-japanese-guard](https://github.com/minorun365/claude-code-japanese-guard) (Apache-2.0). Set `KOREAN_GUARD_DISABLE=1` to turn it off for `claude -p` scripts.

System preferences are not applied automatically:

```bash
./macos-defaults.sh
```

## Using with dev containers

Tell VS Code to use this repository and it gets installed into every new dev container.

Git author details are not in this repo, so pass them via environment variables:

```json
{
  "dotfiles.repository": "saya6k/dotfiles",
  "remote.containers.dotfiles.repository": "saya6k/dotfiles",
  "terminal.integrated.env.linux": {
    "GIT_COMMITTER_NAME": "Your Name",
    "GIT_COMMITTER_EMAIL": "your@email.com",
    "GIT_AUTHOR_NAME": "Your Name",
    "GIT_AUTHOR_EMAIL": "your@email.com"
  }
}
```

## Using with GitHub Codespaces

Nothing. Just works.

## Machine-local files (not in this repo)

| File | What goes in it |
| --- | --- |
| `~/.gitconfig.local` | `user.name` and `user.email`. Created by `install.sh`, which carries the values over from a pre-existing `~/.gitconfig`. |
| `~/.env` | API keys (`DEEPSEEK_API_KEY`, `ZAI_API_KEY`, …). Sourced by `.zshrc` if present. |
| `~/.zshrc-local` | Symlink to `config/.zshrc-local.macos` or `.linux`, picked by `install.sh`. |

## Maintenance

```bash
brew bundle dump --force --no-vscode    # refresh Brewfile after installing apps
brew update && brew upgrade             # keep packages current
./test/run_test                         # verify install.sh on a clean Linux image
```
