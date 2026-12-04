---
icon: material/palette
---

# Dotfiles

MasterRC can set up a fresh machine the way I use mine: terminal, shell, fonts, cursor, wallpapers and the whole KDE desktop.
Everything it changes is recorded, and **every change can be reverted**.

## Install

First update masterrc itself, so it knows the `dotfiles` command:

```bash
masterrc masterrc
```

Then start the installer:

```bash
masterrc dotfiles
```

It shows a checklist of everything it can install. Everything starts selected:

```
What should be installed?  ↑/↓ move · Space toggle · a all · n none · Enter install · q quit

  [x] apps        CLI apps: git, gh, micro, btop, fastfetch, eza, fzf, ...
❯ [x] ghostty     Ghostty terminal with my config and tab style
  [x] fish        Fish config, functions, fisher + tide prompt
  ...
────────────────────────────────────────────────────────────
ghostty
  Installs Ghostty with my config: JetBrains Mono, MateriaDark colors, 75% transparent
  background with blur, pill-style tabs at the bottom, Yakuake keybinds and a
  drop-down quick terminal on F6.
  Already installed: ghostty
  Files: 0 new, 1 replaced (backed up), 1 already the same
```

Move with ++arrow-up++ / ++arrow-down++ (or ++j++ / ++k++), toggle with ++space++, ++a++ selects all, ++n++ none, ++enter++ installs and ++q++ quits.

The panel at the bottom describes the highlighted part: what it does, which apps it would install (and which you already have), and how many of your files it would create or replace on this machine.

You can also skip the checklist and name the parts directly:

```bash
masterrc dotfiles install ghostty fish fonts
```

## Commands

| Command | Description |
| --------- | ------------- |
| `masterrc dotfiles` | opens the selector and installs what you pick |
| `masterrc dotfiles install <parts>` | installs only these parts (`all` for everything) |
| `masterrc dotfiles list` | lists all parts |
| `masterrc dotfiles status` | shows what was changed and how much (+added -removed lines per item) |
| `masterrc dotfiles revert` | undoes everything: original files come back, installed apps and downloads can be removed |
| `masterrc dotfiles capture` | copies my current files from `$HOME` back into the repo (for updating the repo) |

The dotfiles live in the repo, so the first run clones it to `~/.masterrc`.
Set `MASTERRC_REPO=/path/to/masterrc` to use another checkout, and `MASTERRC_YES=1` to install everything without questions.
You can run it again later to add more parts; everything is still reverted together.

## What gets installed

| Part | Details |
| --------- | ------------- |
| `apps` | git, github-cli, micro, btop, fastfetch, eza, fzf, ripgrep, fd, yazi, fortune-mod, cowsay (only the missing ones) |
| `ghostty` | Ghostty + config, pill-style tab bar (`tabs.css`), Yakuake-style quick terminal on ++f6++, and the Ghostty background service (`app-com.mitchellh.ghostty.service`) so windows and ++f6++ open instantly after login |
| `fish` | fish, `config.fish`, fisher + tide (from `fish_plugins`), the music/clock prompt, `aptt`, `megit`, `gsign`, `welcome`, `claude` functions |
| `shell` | makes fish the login shell |
| `fonts` | JetBrains Mono Nerd Font (package, or downloaded), Google Sans Flex |
| `cursor` | Chroma-Black-M, size 32 |
| `wallpapers` | the [wallpapers repo](https://github.com/Master3307/wallpapers) is cloned to `~/Pictures/wallpapers` (~220 MB) |
| `kde-look` | MateriaDark colors, Darkly style, Papirus-Dark icons, fonts, GTK settings |
| `kde-layout` | panels, widgets (incl. audio visualizer and weather widget) and wallpaper per screen. Pick `wallpapers` too, or the background stays empty. |
| `kwin` | effects (wobbly windows, translucency), global shortcuts |
| `keyboard` | German layout |

Apps work best on Arch (pacman, plus yay/paru for AUR). On apt/dnf systems, apps that aren't packaged there are skipped.

!!! info "Log out once"
    `plasmashell` is restarted automatically for the desktop layout.
    Log out and back in once so shortcuts, cursor and fonts fully apply.

## How revert works

- Before a file is overwritten for the first time, the original is saved to `~/.local/state/masterrc/dotfiles/backup/`.
- Files that didn't exist before are deleted again, and so are new empty folders.
- If you edited a file after installing, that version is saved to `~/.local/state/masterrc/dotfiles-edited-<date>/` before the original comes back.
- Only apps that masterrc installed itself are removed (it asks first), and the login shell is set back.
- The Ghostty background service is disabled again if masterrc enabled it. It keeps running until the next login, so your open Ghostty windows stay open.
- Running `masterrc dotfiles` again is safe: the backup always keeps the state from *before the first* install.

## Updating the repo

`dotfiles/files.txt` lists every tracked path, grouped by `[part]`. A new path added under a group is installed with that part. After changing one of those files:

```bash
masterrc dotfiles capture
```

Then review the changes with `git diff` and commit. Paths of this machine (home folder, wallpaper drive) are turned into placeholders, so the files work on every machine.
