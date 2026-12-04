---
icon: material/console
---

# Usage

## Commands

!!! warning "May not 100% work"
    I have updated the entire code and for that reason some commands may not work as intended.
    If you find any bugs, please let me know.

### Core Commands

| Command | Description |
| --------- | ------------- |
| `masterrc aptt`, `masterrc updates`, `masterrc upgrades` | updates pretty much everything nicely (system packages, Flatpak, Snap, Discord, AppMan, Shelly, MasterRC itself, UIA) |
| `masterrc masterrc` | updates just MasterRC from the repo. |
| `masterrc uninstall` | uninstalls MasterRC (asks first). |
| `masterrc help` | shows all commands. |

### Feature Commands

| Command | Description |
| --------- | ------------- |
| `masterrc feature` | installs nerdfetch and fortune |
| `masterrc dotfiles` | lets you pick and install my dotfiles, apps and KDE setup. Also `dotfiles status` and `dotfiles revert`. See [Dotfiles](dotfiles.md). |
| `masterrc hack-install` | installs cmatrix and btop (apt, pacman or dnf) |
| `masterrc discord-install` | installs Discord in debian systems. |
| `masterrc discord-update` | updates Discord in debian systems. |
| `masterrc ugit` | quick github upload: add, commit, pull, push. Stops at the first step that fails. |
| `masterrc megit` | like `ugit`, then merges `dev` into `master`, pushes and switches back to `dev`. Stops at the first step that fails (e.g. a merge conflict). |

### UIA Commands

[Upload Internet Archive](https://gist.github.com/Master3307/167a0ebf150ec72aae1c26d008a84fde) uploads MeTube downloads to the Internet Archive.

| Command | Description |
| --------- | ------------- |
| `masterrc install-uia` | installs UIA to `~/uia` |
| `masterrc setup-uia` | creates `~/channels.txt` and opens it in your `$EDITOR` |
| `masterrc uia` | uploads the channels in `channels.txt` |
| `masterrc update-uia` | updates UIA (also done by `aptt`) |
| `masterrc uninstall-uia` | removes UIA (asks first) |

### Misc Commands

| Command | Description |
| --------- | ------------- |
| `masterrc welcome` | displays the welcome message again |

### Shell Aliases

`~/.bash_custom` adds short aliases for bash, e.g. `aptt`, `updates`, `ugit`, `megit`, `feature`, `welcome`, `welcum`, `uia`, `uuia`, `suia`, `uuuia`, `hack` (cmatrix) and `hacker-interface` (btop).

!!! note "nerdfetch and sudo"
    Older versions installed nerdfetch as root-only and added a sudoers rule so it could run with `sudo` at every terminal start.
    nerdfetch is now installed for everyone, and `aptt` fixes old installs and removes that sudoers rule. The welcome screen never asks for a password.

<!-- TODO: Add more command here and add feedback thing for people to give commands -->