# Global agent instructions

- Machine: macOS on Apple Silicon. Homebrew lives in `/opt/homebrew`.
- Your shell is bash. I use fish, so commands meant for me to run should work in fish.
- Install system tools by adding them to `~/dotfiles/Brewfile`, not with a bare `brew install`.
- Language runtimes are managed by mise (`~/.config/mise/config.toml`).
- Python projects use uv and ruff.
- My dotfiles live in `~/dotfiles` and are symlinked into `$HOME` with GNU Stow. Edit the files there, not copies.
