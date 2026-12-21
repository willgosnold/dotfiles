<img src="assets/icon.svg" width="64" height="64" alt="">

# dotfiles

macOS setup: Homebrew packages and apps from a `Brewfile`, configs symlinked into `$HOME` with [GNU Stow](https://www.gnu.org/software/stow/).

## Install

```bash
git clone https://github.com/willgosnold/dotfiles.git ~/dotfiles
~/dotfiles/install.sh
```

`install.sh` installs Homebrew if needed, runs `brew bundle`, symlinks the configs, makes Homebrew bash the login shell, and sets up an SSH key for GitHub. It's safe to re-run.

## SSH key

Each Mac gets its own key at `~/.ssh/id_ed25519`, named after the computer. The script:

1. creates the key if it doesn't exist. It first asks for a computer name, showing the current one as the default: press Enter to keep it, or type a new name to use it for the key and rename the Mac. Then you choose a passphrase,
2. stores the passphrase in the macOS Keychain, so you only type it once,
3. signs in to `gh` if needed, with permission to manage SSH keys,
4. uploads the key to GitHub unless it's already there,
5. sets `gh` to use SSH, so `gh repo clone` uses `git@github.com:` addresses.

Repos cloned over HTTPS keep using HTTPS. If you lose a Mac, delete its key at https://github.com/settings/keys.

If your GitHub organization uses SSO, authorize the key there: **Configure SSO** next to the key, then **Authorize**.

## Shells

- **bash** is the login shell. Coding agents run commands in it; you never type in it. `~/.bash_profile` only loads Homebrew.
- **fish** is what you use. Ghostty opens it directly. In any built-in terminal that opens bash (T3 Code, VS Code), type `fish`.
- For shortcuts in fish, use `abbr gs 'git status'` rather than `alias`: abbreviations expand as you type, so you see the full command.

## Layout

Each top-level folder is a Stow package that mirrors `$HOME`:

| Package    | Links to                          |
| ---------- | --------------------------------- |
| `bash`     | `~/.bash_profile`                 |
| `fish`     | `~/.config/fish/config.fish`      |
| `starship` | `~/.config/starship.toml`         |
| `git`      | `~/.gitconfig`                    |
| `ghostty`  | `~/.config/ghostty/config`        |
| `ssh`      | `~/.ssh/config`                   |

To add a package, create `<name>/` with the files at their paths relative to `$HOME`, then add `<name>` to `PACKAGES` in `install.sh`.

If Stow reports a conflict, an existing file is in the way: move it aside (or into the package) and re-run.

Always stow with `--no-folding` (as `install.sh` does). Without it, Stow links a whole directory like `~/.claude` when it doesn't exist yet, and everything the app writes there (sessions, tokens) lands in the repo:

```bash
stow --dir ~/dotfiles --target ~ --no-folding --restow <package>
```

## Updating

```bash
brew bundle --file=~/dotfiles/Brewfile            # install anything new
brew bundle cleanup --file=~/dotfiles/Brewfile    # list what's installed but not in the Brewfile
brew bundle dump --file=~/dotfiles/Brewfile --force   # overwrite the Brewfile with what's installed
```
