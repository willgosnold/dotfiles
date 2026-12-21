# Homebrew (Apple Silicon first, then Intel)
if test -x /opt/homebrew/bin/brew
    /opt/homebrew/bin/brew shellenv | source
else if test -x /usr/local/bin/brew
    /usr/local/bin/brew shellenv | source
end

fish_add_path ~/.local/bin

if status is-interactive
    set -g fish_greeting

    # Homebrew: upgrade everything, or install what's new in the Brewfile
    abbr --add bup 'brew upgrade && brew cleanup'
    abbr --add bbund 'brew bundle --file ~/dotfiles/Brewfile'

    type -q starship; and starship init fish | source
    type -q zoxide; and zoxide init fish | source
    type -q fzf; and fzf --fish | source
end

type -q mise; and mise activate fish | source
