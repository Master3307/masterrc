# Commands to run in interactive sessions can go here
if status is-interactive
    # No greeting
    set fish_greeting

    # Colors
    if test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
        cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt
    end

    # Show custom welcome screen, if masterrc is available
    if type -q masterrc
        masterrc welcome
    end

    # Aliases
    # kitty doesn't clear properly so we need to do this weird printing
    alias clear "printf '\033[2J\033[3J\033[1;1H'"
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    alias pamcan pacman
    alias q 'qs -c ii'

    if test "$TERM" != "linux"
        alias ls 'eza --icons'
    end

    if test "$TERM" = "xterm-kitty"
        alias ssh 'kitten ssh'
    end
end

# pnpm
set -gx PNPM_HOME "@HOME@/.local/share/pnpm"

if not string match -q -- "$PNPM_HOME/bin" $PATH
    set -gx PATH "$PNPM_HOME/bin" $PATH
end
# pnpm end
