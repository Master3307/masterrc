---
icon: material/palette
---

# Dotfiles

MasterRC can set up a fresh machine the way I use mine: terminal, shell, fonts, cursor, wallpapers and the whole KDE desktop.
Everything it changes is recorded, and **every change can be reverted**.

## Commands

| Command | Description |
| --------- | ------------- |
| `masterrc dotfiles` | installs everything below (asks first) |
| `masterrc dotfiles status` | shows what was changed and how much (+added -removed lines per file) |
| `masterrc dotfiles revert` | undoes everything: original files come back, installed apps and downloads can be removed |
| `masterrc dotfiles capture` | copies my current files from `$HOME` back into the repo (for updating the repo) |

The dotfiles live in the repo, so the first run clones it to `~/.masterrc`.
Set `MASTERRC_REPO=/path/to/masterrc` to use another checkout, and `MASTERRC_YES=1` to answer every question with yes.

## What gets installed

| Part | Details |
| --------- | ------------- |
| Ghostty | config + pill-style tab bar (`tabs.css`), Yakuake-style quick terminal on ++f6++ |
| Fish | `config.fish`, fisher + tide (installed from `fish_plugins`), the music/clock prompt, `aptt`, `megit`, `gsign`, `welcome`, `claude` functions. Fish becomes the login shell. |
| Fonts | JetBrains Mono Nerd Font (package, or downloaded), Google Sans Flex |
| Cursor | Chroma-Black-M, size 32 |
| Wallpapers | the [wallpapers repo](https://github.com/Master3307/wallpapers) is cloned to `~/Pictures/wallpapers` |
| KDE look | MateriaDark colors, Darkly style, Papirus-Dark icons, fonts, GTK settings |
| KDE desktop | panels, widgets (incl. audio visualizer and weather widget) and wallpaper per screen |
| KWin | effects (wobbly windows, translucency), global shortcuts |
| Keyboard | German layout |
| Apps | git, github-cli, micro, btop, fastfetch, eza, fzf, ripgrep, fd, yazi, fortune-mod, cowsay, fish, ghostty, papirus-icon-theme, darkly (only the missing ones) |

Apps work best on Arch (pacman, plus yay/paru for AUR). On apt/dnf systems, apps that aren't packaged there are skipped.

!!! info "Log out once"
    `plasmashell` is restarted automatically for the desktop layout.
    Log out and back in once so shortcuts, cursor and fonts fully apply.

## How revert works

- Before a file is overwritten for the first time, the original is saved to `~/.local/state/masterrc/dotfiles/backup/`.
- Files that didn't exist before are deleted again, and so are new empty folders.
- If you edited a file after installing, that version is saved to `~/.local/state/masterrc/dotfiles-edited-<date>/` before the original comes back.
- Only apps that masterrc installed itself are removed (it asks first), and the login shell is set back.
- Running `masterrc dotfiles` again is safe: the backup always keeps the state from *before the first* install.

## Updating the repo

`dotfiles/files.txt` lists every tracked path. After changing one of those files:

```bash
masterrc dotfiles capture
```

Then review the changes with `git diff` and commit. Paths of this machine (home folder, wallpaper drive) are turned into placeholders, so the files work on every machine.
