#!/usr/bin/env bash
# Bootstrap a Mac from this repo: Homebrew, Brewfile, symlinked configs, Homebrew bash as login shell.
# Safe to re-run.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES=(bash fish starship git ghostty mise claude codex)

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This setup targets macOS (the Brewfile uses casks)." >&2
  exit 1
fi

# 1. Homebrew
if ! command -v brew >/dev/null 2>&1; then
  echo "==> Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# 2. Packages and apps
echo "==> Installing Brewfile"
brew bundle --file="$DOTFILES/Brewfile"

# 3. Symlink configs into $HOME. Stow refuses to overwrite existing files:
#    move any conflicting file it reports out of the way and re-run.
#    --no-folding links individual files, never whole directories, so files
#    apps write next to their config (fish_variables, Claude sessions, tokens)
#    stay out of the repo.
echo "==> Linking configs: ${PACKAGES[*]}"
stow --dir="$DOTFILES" --target="$HOME" --no-folding --restow "${PACKAGES[@]}"

# 4. Homebrew bash as the login shell, so agents get a modern bash.
#    You use fish interactively: Ghostty launches it directly (see ghostty/).
BASH_PATH="$(brew --prefix)/bin/bash"
if ! grep -qxF "$BASH_PATH" /etc/shells; then
  echo "==> Adding $BASH_PATH to /etc/shells (needs sudo)"
  echo "$BASH_PATH" | sudo tee -a /etc/shells >/dev/null
fi
if [[ "$(dscl . -read "/Users/$USER" UserShell | awk '{print $2}')" != "$BASH_PATH" ]]; then
  echo "==> Setting Homebrew bash as login shell"
  chsh -s "$BASH_PATH"
fi

echo "==> Done. Open a new terminal."
