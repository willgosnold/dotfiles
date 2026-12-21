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
# Don't stop the whole setup if one app fails (e.g. an existing app that can't
# be adopted); report it and carry on.
if ! brew bundle --file="$DOTFILES/Brewfile"; then
  echo "==> Some Brewfile entries failed (see above). Fix them, then re-run install.sh." >&2
fi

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

# 5. Work email for work repos, picked by the repo's GitHub organization, so it
#    works in any folder at any company. Answers go in ~/.gitconfig.local (not in
#    this repo), which ~/.gitconfig includes. Asked once per machine: delete
#    ~/.gitconfig.local and re-run to be asked again.
LOCAL_GITCONFIG="$HOME/.gitconfig.local"
if [[ ! -f "$LOCAL_GITCONFIG" ]]; then
  read -rp "Work email (leave blank to skip): " WORK_EMAIL
  WORK_ORGS=""
  if [[ -n "$WORK_EMAIL" ]]; then
    read -rp "Work GitHub organization(s), space-separated: " WORK_ORGS
  fi
  {
    echo "# Machine-specific git settings, written by ~/dotfiles/install.sh."
    echo "# Delete this file and re-run install.sh to be asked again."
    if [[ -n "$WORK_EMAIL" && -n "$WORK_ORGS" ]]; then
      for ORG in $WORK_ORGS; do
        for URL in "git@github.com:$ORG/**" "ssh://git@github.com/$ORG/**" "https://github.com/$ORG/**"; do
          printf '[includeIf "hasconfig:remote.*.url:%s"]\n\tpath = ~/.gitconfig.work\n' "$URL"
        done
      done
    fi
  } >"$LOCAL_GITCONFIG"
  if [[ -n "$WORK_EMAIL" && -n "$WORK_ORGS" ]]; then
    printf '[user]\n\temail = %s\n' "$WORK_EMAIL" >"$HOME/.gitconfig.work"
    echo "==> Using $WORK_EMAIL for repos in: $WORK_ORGS"
  elif [[ -n "$WORK_EMAIL" ]]; then
    echo "==> No organization given, so no work email set."
  fi
fi

# 6. Per-machine SSH key for GitHub, protected by a passphrase kept in the Keychain.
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
