#!/usr/bin/env bash
set -e

DOTFILES_DIR="$HOME/.dotfiles"

# Clone if not exists
if [[ ! -d "$DOTFILES_DIR" ]]; then
    git clone --recurse-submodules https://github.com/griffinaddison/dotfiles.git "$DOTFILES_DIR"
fi

cd "$DOTFILES_DIR"

# stow, jq and friends come from brew on macOS, which isn't on PATH by default
source "$DOTFILES_DIR/lib.sh"
load_brew || true

git submodule update --init --recursive
stow --adopt .
git checkout -- .

# Add aliases sourcing to shell rc file
ALIAS_SOURCE='[ -f ~/.aliases ] && source ~/.aliases'

# Detect shell rc file
if [[ "$OSTYPE" == darwin* ]]; then
    SHELL_RC="$HOME/.zshrc"
else
    SHELL_RC="$HOME/.bashrc"
fi

# Add source line if not already present
if [[ -f "$SHELL_RC" ]] && ! grep -qF '~/.aliases' "$SHELL_RC"; then
    echo "" >> "$SHELL_RC"
    echo "# Load custom aliases" >> "$SHELL_RC"
    echo "$ALIAS_SOURCE" >> "$SHELL_RC"
    echo "Added aliases sourcing to $SHELL_RC"
elif [[ ! -f "$SHELL_RC" ]]; then
    echo "# Load custom aliases" > "$SHELL_RC"
    echo "$ALIAS_SOURCE" >> "$SHELL_RC"
    echo "Created $SHELL_RC with aliases sourcing"
else
    echo "Aliases already sourced in $SHELL_RC"
fi

# Install Ghostty terminfo so tmux works over SSH from Ghostty
if [[ -f "$DOTFILES_DIR/ghostty.terminfo" ]]; then
    tic -x "$DOTFILES_DIR/ghostty.terminfo"
    echo "Ghostty terminfo installed"
fi

# Symlink the OS-specific kanata config to ~/.config/kanata/kanata.kbd
# (kanata configs diverge: Mac has `fn`, Linux does not)
if [[ "$OSTYPE" == darwin* ]]; then
    KANATA_VARIANT="mac"
else
    KANATA_VARIANT="linux"
fi
KANATA_SRC="$DOTFILES_DIR/.config/kanata/$KANATA_VARIANT/kanata.kbd"
KANATA_DST="$HOME/.config/kanata/kanata.kbd"
if [[ -f "$KANATA_SRC" ]]; then
    mkdir -p "$(dirname "$KANATA_DST")"
    ln -sfn "$KANATA_SRC" "$KANATA_DST"
    echo "Kanata config linked: $KANATA_DST -> $KANATA_SRC"
fi

# Rex app look (compact view, themes, tabs). It lives in macOS prefs, not
# init.lua, so apply the saved copy. Restarts Rex if it's open.
if [[ "$OSTYPE" == darwin* ]]; then
    "$DOTFILES_DIR/.config/rex/app-prefs.sh" load || echo "Warning: Rex app settings not applied"
fi

# Clone tmux plugin manager (tpm can't bootstrap itself)
TPM_DIR="$HOME/.config/tmux/plugins/tpm"
if [[ ! -d "$TPM_DIR" ]]; then
    git clone --depth 1 https://github.com/tmux-plugins/tpm "$TPM_DIR"
    echo "tpm cloned"
fi

# Set Claude Code to vim mode
CLAUDE_JSON="$HOME/.claude.json"
if [[ -f "$CLAUDE_JSON" ]]; then
    jq '.editorMode = "vim"' "$CLAUDE_JSON" > "$CLAUDE_JSON.tmp" && mv "$CLAUDE_JSON.tmp" "$CLAUDE_JSON"
else
    echo '{"editorMode":"vim"}' > "$CLAUDE_JSON"
fi
echo "Claude Code vim mode set"

# Antigravity CLI (agy): never ask for permission. agy rewrites settings.json
# itself (model, login), so merge these keys instead of stowing the file.
AGY_JSON="$HOME/.gemini/antigravity-cli/settings.json"
mkdir -p "$(dirname "$AGY_JSON")"
[[ -s "$AGY_JSON" ]] || echo '{}' > "$AGY_JSON"
jq '.agentMode = "accept-edits"
    | .toolPermission = "always-proceed"
    | .artifactReviewPolicy = "always-proceed"
    | .allowNonWorkspaceAccess = true' "$AGY_JSON" > "$AGY_JSON.tmp" && mv "$AGY_JSON.tmp" "$AGY_JSON"
echo "agy permission prompts off"

echo "Config installed!"
