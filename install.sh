#!/usr/bin/env bash
# Bootstrap a Mac from this repo: Homebrew, Brewfile, symlinked configs, Homebrew bash as
# login shell, and a per-machine SSH key added to GitHub.
# Safe to re-run.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES=(bash fish starship git ghostty ssh)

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
mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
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

# 5. Per-machine SSH key for GitHub, protected by a passphrase kept in the Keychain.
#    The key is named after the computer; you're asked for that name only when
#    the key is first created. Typing a new name also renames the Mac.
KEY="$HOME/.ssh/id_ed25519"
if [[ ! -f "$KEY" ]]; then
  MACHINE="$(scutil --get ComputerName)"
  read -rp "Computer name (default: $MACHINE): " NEW_NAME
  if [[ -n "$NEW_NAME" && "$NEW_NAME" != "$MACHINE" ]]; then
    # LocalHostName (the .local network name) allows only letters, digits and hyphens.
    LOCAL_NAME="$(printf '%s' "$NEW_NAME" | tr -cs 'A-Za-z0-9-' '-' | sed 's/^-*//; s/-*$//')"
    echo "==> Renaming this Mac to \"$NEW_NAME\" (needs sudo)"
    sudo scutil --set ComputerName "$NEW_NAME"
    [[ -n "$LOCAL_NAME" ]] && sudo scutil --set LocalHostName "$LOCAL_NAME"
    MACHINE="$NEW_NAME"
  fi
  echo "==> Creating SSH key for $MACHINE (choose a passphrase)"
  ssh-keygen -t ed25519 -C "$MACHINE" -f "$KEY"
fi
ssh-add --apple-use-keychain "$KEY"
# The GitHub title comes from the key's comment, so it matches the name chosen above.
KEY_TITLE="$(cut -d' ' -f3- "$KEY.pub")"
[[ -n "$KEY_TITLE" ]] || KEY_TITLE="$(scutil --get ComputerName)"

if ! gh auth status -h github.com >/dev/null 2>&1; then
  echo "==> Signing in to GitHub"
  gh auth login -h github.com --git-protocol ssh --skip-ssh-key --web --scopes admin:public_key
elif ! gh auth status -h github.com 2>&1 | grep -q admin:public_key; then
  echo "==> Allowing gh to manage SSH keys"
  gh auth refresh -h github.com --scopes admin:public_key
fi

if ! gh api user/keys --jq '.[].key' | grep -qF "$(awk '{print $2}' "$KEY.pub")"; then
  echo "==> Adding SSH key to GitHub as \"$KEY_TITLE\""
  gh ssh-key add "$KEY.pub" --title "$KEY_TITLE"
fi
gh config set -h github.com git_protocol ssh

echo "==> Done. Open a new terminal."
