#!/usr/bin/env bash
# MasterRC dotfiles: install, revert, status and capture.
#
#   dotfiles.sh install   copy dotfiles/home/ into $HOME, install apps, wallpapers, fish plugins, login shell
#   dotfiles.sh revert    undo everything install did (original files come back from the backup)
#   dotfiles.sh status    list what install changed and how much
#   dotfiles.sh capture   copy the current files from $HOME (see files.txt) back into this repo
#
# Every change is recorded under $STATE, so revert always knows what to undo:
#   meta/<path>.kind   "created" (did not exist before) or "replaced" (original is in backup/<path>)
#   meta/<path>.stat   how much it changed: "+added -removed" lines, "binary" or "link"
#   meta/<path>.sha    checksum of what install wrote (to spot later edits)
#   log.tsv            packages, downloads, created folders and the old login shell

set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO/home"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/masterrc/dotfiles"
LOG="$STATE/log.tsv"
WALLPAPER_REPO="https://github.com/Master3307/wallpapers"
WALLPAPER_DIR="$HOME/Pictures/wallpapers"

# Packages (Arch names; mapped for apt/dnf below). "CLI essentials" + what the dotfiles need.
PACKAGES=(git github-cli micro btop fastfetch eza fzf ripgrep fd yazi fortune-mod cowsay
          fish ghostty ttf-jetbrains-mono-nerd papirus-icon-theme darkly-bin)

# capture: machine paths -> placeholders. install turns them back into this machine's paths.
CAPTURE_SED=(
  -e "s|/mnt/Master_Driv/_2_Medien/Pictures/wallpaper/\{0,1\}|@WALLPAPERS@/|g"
  -e "s|/media/$USER/Master_Driv/_2_Medien/Pictures/wallpaper/\{0,1\}|@WALLPAPERS@/|g"
  -e "s|/mnt/Master_Driv/_2_Medien/Pictures/MasterStart.png|@HOME@/.local/share/icons/MasterStart.png|g"
  -e "s|$HOME/Pictures/wallpapers|@WALLPAPERS@|g"
  -e "s|$HOME|@HOME@|g"
)
INSTALL_SED=(-e "s|@WALLPAPERS@|$WALLPAPER_DIR|g" -e "s|@HOME@|$HOME|g")

R='\e[0m'; RED='\e[31m'; GREEN='\e[32m'; YELLOW='\e[33m'; PURPLE='\e[35m'; DIM='\e[2m'

if [ "$(id -u)" -eq 0 ] || [ -n "${TERMUX_VERSION:-}" ]; then sudo=""; else sudo="sudo"; fi

say()  { printf "${PURPLE}==>${R} %s\n" "$*"; }
ok()   { printf "${GREEN}[✓]${R} %s\n" "$*"; }
warn() { printf "${YELLOW}[!]${R} %s\n" "$*"; }
err()  { printf "${RED}[✗]${R} %s\n" "$*" >&2; }

ask() { # ask "question" -> 0 on yes. Reads the terminal, so it works inside curl | bash too.
  local a
  [ "${MASTERRC_YES:-}" = 1 ] && return 0   # unattended: MASTERRC_YES=1 masterrc dotfiles
  has_tty || return 1
  read -r -p "$1 [y/N] " a </dev/tty || return 1
  case "$a" in [yY]|[yY][eE][sS]) return 0 ;; *) return 1 ;; esac
}

log_add() { # log_add type value [extra] -- once per line
  local line
  line="$(printf '%s\t' "$@")"; line="${line%$'\t'}"
  mkdir -p "$STATE"
  grep -Fqx -- "$line" "$LOG" 2>/dev/null || printf '%s\n' "$line" >> "$LOG"
}

has_tty() { (exec </dev/tty) 2>/dev/null; }

is_text() { [ -f "$1" ] && grep -Iq . "$1" 2>/dev/null; }


# ---------------------------------------------------------------- KDE ---

PLASMA_STOPPED=false

plasma_stop() { # plasmashell rewrites its layout file when it exits, so stop it before touching it
  pgrep -x plasmashell >/dev/null 2>&1 || return 0
  say "Stopping plasmashell while the desktop layout is changed..."
  if systemctl --user is-active --quiet plasma-plasmashell.service 2>/dev/null; then
    systemctl --user stop plasma-plasmashell.service
  else
    kquitapp6 plasmashell >/dev/null 2>&1 || kquitapp5 plasmashell >/dev/null 2>&1
  fi
  local i
  for i in $(seq 50); do pgrep -x plasmashell >/dev/null || break; sleep 0.2; done
  PLASMA_STOPPED=true
}

plasma_start() {
  [ "$PLASMA_STOPPED" = true ] || return 0
  if systemctl --user cat plasma-plasmashell.service >/dev/null 2>&1; then
    systemctl --user start plasma-plasmashell.service
  else
    (kstart plasmashell >/dev/null 2>&1 &)
  fi
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  PLASMA_STOPPED=false
  ok "plasmashell restarted. Log out and back in once so shortcuts, cursor and fonts fully apply."
}

trap 'plasma_start' EXIT


# ----------------------------------------------------------- packages ---

pkg_mgr() {
  if command -v pacman >/dev/null 2>&1; then echo pacman
  elif command -v apt >/dev/null 2>&1; then echo apt
  elif command -v dnf >/dev/null 2>&1; then echo dnf
  fi
}

pkg_name() { # Arch name -> name for this package manager (empty = not available there)
  local mgr="$1" p="$2"
  [ "$mgr" = pacman ] && { echo "$p"; return; }
  case "$p" in
    github-cli) echo gh ;;
    fd) echo fd-find ;;
    ttf-jetbrains-mono-nerd|darkly-bin|ghostty) echo "" ;;  # installed another way or not packaged
    yazi) [ "$mgr" = dnf ] && echo "" || echo yazi ;;
    *) echo "$p" ;;
  esac
}

pkg_installed() {
  case "$1" in
    pacman) pacman -Qq "$2" >/dev/null 2>&1 ;;
    apt)    dpkg -s "$2" >/dev/null 2>&1 ;;
    dnf)    rpm -q "$2" >/dev/null 2>&1 ;;
  esac
}

pkg_install() {
  local mgr="$1" p="$2" helper=""
  case "$mgr" in
    pacman)
      if pacman -Si "$p" >/dev/null 2>&1; then
        $sudo pacman -S --needed --noconfirm "$p" >/dev/null 2>&1 </dev/null
      else
        command -v paru >/dev/null 2>&1 && helper=paru
        command -v yay >/dev/null 2>&1 && helper=yay
        [ -n "$helper" ] || return 1
        "$helper" -S --needed --noconfirm "$p" >/dev/null 2>&1 </dev/null
      fi ;;
    apt) $sudo apt install -y "$p" >/dev/null 2>&1 </dev/null ;;
    dnf) $sudo dnf install -y "$p" >/dev/null 2>&1 </dev/null ;;
  esac
}

install_packages() {
  local mgr p name
  mgr="$(pkg_mgr)"
  if [ -z "$mgr" ]; then warn "No supported package manager (pacman, apt, dnf). Skipping apps."; return; fi
  say "Installing missing apps ($mgr)..."
  if [ -n "$sudo" ]; then sudo -v || { err "sudo failed, skipping apps."; return; }; fi
  [ "$mgr" = apt ] && $sudo apt update >/dev/null 2>&1
  for p in "${PACKAGES[@]}"; do
    name="$(pkg_name "$mgr" "$p")"
    [ -n "$name" ] || continue
    if pkg_installed "$mgr" "$name"; then
      printf "${DIM}    %s already installed${R}\n" "$name"
    elif pkg_install "$mgr" "$name"; then
      log_add pkg "$name" "$mgr"
      ok "$name installed"
    else
      warn "$name could not be installed (skipped)"
    fi
  done
}

install_font_fallback() { # JetBrains Mono Nerd Font when no package provided it
  local dir="$HOME/.local/share/fonts/JetBrainsMonoNerd"
  fc-list 2>/dev/null | grep -qi "JetBrainsMono.*Nerd" && return 0
  [ -e "$dir" ] && return 0
  say "Downloading JetBrains Mono Nerd Font..."
  mkdir -p "$dir"
  if curl -fsSL "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz" | tar -xJ -C "$dir"; then
    log_add tree "$dir"
    ok "JetBrains Mono Nerd Font installed to $dir"
  else
    rm -rf "$dir"
    warn "Font download failed (skipped)"
  fi
}


# -------------------------------------------------------------- files ---

note_new_dirs() { # log every folder mkdir -p is about to create, so revert can remove them again
  local d="$1" missing=()
  while [ ! -e "$d" ] && [ "$d" != "$HOME" ] && [ "$d" != "/" ]; do
    missing+=("$d"); d="$(dirname "$d")"
  done
  for d in "${missing[@]}"; do log_add dir "$d"; done
}

install_file() { # install_file <path relative to $HOME>
  local rel="$1" src="$SRC/$1" dst="$HOME/$1" meta="$STATE/meta/$1" tmp kind base added removed

  tmp="$(mktemp)"
  if [ -L "$src" ]; then
    rm -f "$tmp"; ln -s "$(readlink "$src")" "$tmp"
  elif is_text "$src"; then
    sed "${INSTALL_SED[@]}" "$src" > "$tmp"; chmod --reference="$src" "$tmp"
  else
    cp -p "$src" "$tmp"
  fi

  # already identical: nothing to do
  if [ -L "$tmp" ] && [ -L "$dst" ] && [ "$(readlink "$tmp")" = "$(readlink "$dst")" ]; then rm -f "$tmp"; return 1; fi
  if [ ! -L "$tmp" ] && [ ! -L "$dst" ] && [ -f "$dst" ] && cmp -s "$tmp" "$dst"; then rm -f "$tmp"; return 1; fi

  mkdir -p "$(dirname "$meta")"
  if [ ! -f "$meta.kind" ]; then # first time: keep the original, it is what revert restores
    if [ -e "$dst" ] || [ -L "$dst" ]; then
      mkdir -p "$(dirname "$STATE/backup/$rel")"
      cp -a "$dst" "$STATE/backup/$rel"
      echo replaced > "$meta.kind"
    else
      echo created > "$meta.kind"
    fi
  fi
  kind="$(cat "$meta.kind")"

  note_new_dirs "$(dirname "$dst")"
  mkdir -p "$(dirname "$dst")"
  rm -f "$dst"
  mv "$tmp" "$dst"

  if [ -L "$dst" ]; then
    echo link > "$meta.stat"
  elif is_text "$dst"; then
    base=/dev/null
    [ "$kind" = replaced ] && [ -f "$STATE/backup/$rel" ] && base="$STATE/backup/$rel"
    added="$(diff "$base" "$dst" | grep -c '^>')"
    removed="$(diff "$base" "$dst" | grep -c '^<')"
    echo "+$added -$removed" > "$meta.stat"
  else
    echo binary > "$meta.stat"
  fi
  [ -L "$dst" ] && echo link > "$meta.sha" || sha256sum "$dst" | cut -d' ' -f1 > "$meta.sha"
  return 0
}

install_files() {
  local rel n=0 kde=false
  [ -d "$SRC" ] || { err "No dotfiles found at $SRC"; return 1; }
  # only stop plasmashell when its layout actually changes
  if [ -f "$SRC/.config/plasma-org.kde.plasma.desktop-appletsrc" ] && \
     ! cmp -s <(sed "${INSTALL_SED[@]}" "$SRC/.config/plasma-org.kde.plasma.desktop-appletsrc") "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"; then
    kde=true
  fi
  [ "$kde" = true ] && plasma_stop
  say "Copying dotfiles..."
  while IFS= read -r -d '' rel; do
    rel="${rel#"$SRC"/}"
    install_file "$rel" && n=$((n + 1))
  done < <(find "$SRC" \( -type f -o -type l \) -print0 | sort -z)
  ok "$n file(s) written"
}


# -------------------------------------------------------------- extras ---

install_wallpapers() {
  if [ -d "$WALLPAPER_DIR/.git" ]; then
    say "Updating wallpapers..."
    git -C "$WALLPAPER_DIR" pull --ff-only -q && ok "Wallpapers up to date"
  elif [ -e "$WALLPAPER_DIR" ]; then
    warn "$WALLPAPER_DIR exists but is not the wallpapers repo (left alone)"
  else
    say "Cloning wallpapers (~220 MB)..."
    note_new_dirs "$(dirname "$WALLPAPER_DIR")"
    mkdir -p "$(dirname "$WALLPAPER_DIR")"
    if git clone -q "$WALLPAPER_REPO" "$WALLPAPER_DIR"; then
      log_add tree "$WALLPAPER_DIR"
      ok "Wallpapers in $WALLPAPER_DIR"
    else
      warn "Wallpaper clone failed (skipped)"
    fi
  fi
}

install_fish_plugins() { # fisher + tide from fish_plugins; files fisher adds are logged for revert
  command -v fish >/dev/null 2>&1 || return 0
  [ -f "$HOME/.config/fish/fish_plugins" ] || return 0
  local before after f
  before="$(mktemp)"; after="$(mktemp)"
  find "$HOME/.config/fish" -type f | sort > "$before"
  say "Installing fish plugins (fisher, tide)..."
  if fish -c 'functions -q fisher; or curl -fsSL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source; and fisher update' >/dev/null 2>&1; then
    ok "Fish plugins installed"
  else
    warn "Fish plugin install failed (skipped)"
  fi
  find "$HOME/.config/fish" -type f | sort > "$after"
  while IFS= read -r f; do
    case "$f" in */fish_variables*) continue ;; esac
    [ -f "$STATE/meta/${f#"$HOME"/}.kind" ] || log_add extra "$f"
  done < <(comm -13 "$before" "$after")
  rm -f "$before" "$after"
}

set_login_shell() {
  local fish_bin current
  fish_bin="$(command -v fish 2>/dev/null)" || return 0
  current="$(getent passwd "$USER" | cut -d: -f7)"
  [ "$current" = "$fish_bin" ] && return 0
  [ "$(basename "$current")" = fish ] && return 0
  has_tty || { warn "No terminal, skipping login shell change (run: chsh -s $fish_bin)"; return 0; }
  say "Setting fish as login shell (asks for your password)..."
  if chsh -s "$fish_bin" </dev/tty; then
    log_add shell "$current"
    ok "Login shell: $fish_bin (was $current)"
  else
    warn "chsh failed (login shell unchanged)"
  fi
}


# ------------------------------------------------------------- status ---

print_status() { # one line per entry of files.txt (a whole cursor theme is one line), then totals
  local f rel kind stat sha now drift
  if [ ! -d "$STATE/meta" ] && [ ! -s "$LOG" ]; then
    echo "Nothing installed by masterrc dotfiles."
    return 0
  fi
  printf "\n${PURPLE}Files${R} ${DIM}(+added -removed lines compared to before install)${R}\n"
  # rows: path <TAB> kind <TAB> stat <TAB> edited(0/1)
  while IFS= read -r -d '' f; do
    rel="${f#"$STATE/meta/"}"; rel="${rel%.kind}"
    kind="$(cat "$f")"; stat="$(cat "$STATE/meta/$rel.stat" 2>/dev/null)"
    sha="$(cat "$STATE/meta/$rel.sha" 2>/dev/null)"
    drift=0
    if [ -f "$HOME/$rel" ] && [ ! -L "$HOME/$rel" ] && [ "$sha" != link ]; then
      now="$(sha256sum "$HOME/$rel" | cut -d' ' -f1)"
      [ "$now" != "$sha" ] && drift=1
    elif [ ! -e "$HOME/$rel" ] && [ ! -L "$HOME/$rel" ]; then
      drift=1
    fi
    printf '%s\t%s\t%s\t%s\n' "$rel" "$kind" "$stat" "$drift"
  done < <(find "$STATE/meta" -name '*.kind' -print0 2>/dev/null | sort -z) |
  awk -F'\t' -v Y="$(printf "$YELLOW")" -v RS_="$(printf "$R")" -v P="$(printf "$PURPLE")" '
    FNR == NR { sub(/#.*/, ""); gsub(/^[ \t]+|[ \t]+$/, ""); if ($0 != "") entry[++n] = $0; next }
    {
      key = $1
      for (i = 1; i <= n; i++) if ($1 == entry[i] || index($1, entry[i] "/") == 1) { key = entry[i]; break }
      if (!(key in files)) order[++m] = key
      files[key]++; kinds[key] = (key in kinds && kinds[key] != $2) ? "mixed" : $2
      if ($3 ~ /^\+[0-9]+ -[0-9]+$/) { split($3, s, " "); add[key] += substr(s[1], 2); rem[key] += substr(s[2], 2); ta += substr(s[1], 2); tr += substr(s[2], 2) }
      else other[key]++
      edited[key] += $4
      if ($2 == "created") tc++; else trp++
    }
    END {
      for (j = 1; j <= m; j++) {
        k = order[j]
        what = (k in add) ? sprintf("+%d -%d", add[k], rem[k]) : "binary"
        if ((k in add) && other[k]) what = what " +" other[k] " bin"
        cnt = files[k] > 1 ? sprintf("%d files", files[k]) : ""
        printf "  %-8s %-16s %-10s ~/%s%s\n", kinds[k], what, cnt, k, edited[k] ? Y " (" edited[k] " edited since install)" RS_ : ""
      }
      printf "\n%sTotal:%s %d file(s) created, %d replaced, +%d -%d lines\n", P, RS_, tc, trp, ta, tr
    }' "$REPO/files.txt" -

  if [ -s "$LOG" ]; then
    printf "\n${PURPLE}Other changes${R}\n"
    awk -F'\t' '
      $1=="pkg"   {print "  package  " $2 " (" $3 ")"}
      $1=="tree"  {print "  download " $2}
      $1=="extra" {print "  plugin   " $2}
      $1=="shell" {print "  shell    login shell changed (was " $2 ")"}
      $1=="dir"   {d++}
      END { if (d) print "  folders  " d " new folder(s), removed again on revert when empty" }' "$LOG"
  fi
  printf "\nRevert everything with: ${RED}masterrc dotfiles revert${R}\n\n"
}


# ------------------------------------------------------------- revert ---

revert() {
  local f rel kind sha now keep line type value extra mgr pkgs=() trees=() ts
  if [ ! -d "$STATE/meta" ] && [ ! -s "$LOG" ]; then
    echo "Nothing to revert."
    return 0
  fi
  print_status
  ask "Revert all of this?" || { echo "Revert cancelled."; return 1; }

  ts="$(date +%Y%m%d-%H%M%S)"
  keep="$STATE/../dotfiles-edited-$ts"
  [ -f "$STATE/meta/.config/plasma-org.kde.plasma.desktop-appletsrc.kind" ] && plasma_stop

  while IFS= read -r -d '' f; do
    rel="${f#"$STATE/meta/"}"; rel="${rel%.kind}"
    kind="$(cat "$f")"; sha="$(cat "$STATE/meta/$rel.sha" 2>/dev/null)"
    # edited after install? keep that version too, nothing gets lost
    if [ -f "$HOME/$rel" ] && [ ! -L "$HOME/$rel" ] && [ "$sha" != link ]; then
      now="$(sha256sum "$HOME/$rel" | cut -d' ' -f1)"
      if [ "$now" != "$sha" ]; then
        mkdir -p "$(dirname "$keep/$rel")"; cp -a "$HOME/$rel" "$keep/$rel"
      fi
    fi
    rm -f "$HOME/$rel"
    if [ "$kind" = replaced ]; then
      mkdir -p "$(dirname "$HOME/$rel")"
      cp -a "$STATE/backup/$rel" "$HOME/$rel"
    fi
  done < <(find "$STATE/meta" -name '*.kind' -print0 2>/dev/null)
  ok "Files restored"
  [ -d "$keep" ] && warn "Files you edited after install were saved to $keep"

  if [ -s "$LOG" ]; then
    while IFS=$'\t' read -r type value extra; do
      case "$type" in
        extra) rm -f "$value" ;;
        shell)
          if has_tty; then
            say "Restoring login shell to $value (asks for your password)..."
            chsh -s "$value" </dev/tty && ok "Login shell: $value"
          else
            warn "No terminal: restore your shell with: chsh -s $value"
          fi ;;
        pkg)  pkgs+=("$value"); mgr="$extra" ;;
        tree) trees+=("$value") ;;
      esac
    done < <(tac "$LOG")

    if [ "${#trees[@]}" -gt 0 ]; then
      printf '  %s\n' "${trees[@]}"
      if ask "Delete these downloads (wallpapers, fonts)?"; then rm -rf "${trees[@]}"; ok "Downloads deleted"; fi
    fi
    if [ "${#pkgs[@]}" -gt 0 ]; then
      printf '  %s\n' "${pkgs[@]}"
      if ask "Uninstall these ${#pkgs[@]} app(s) that masterrc installed?"; then
        case "$mgr" in
          pacman) $sudo pacman -Rns --noconfirm "${pkgs[@]}" ;;
          apt)    $sudo apt remove -y "${pkgs[@]}" ;;
          dnf)    $sudo dnf remove -y "${pkgs[@]}" ;;
        esac && ok "Apps removed"
      fi
    fi
    # folders install created, deepest first, only if empty now
    grep '^dir' "$LOG" | cut -f2 | sort -r | while IFS= read -r line; do rmdir "$line" 2>/dev/null; done
  fi

  command -v fc-cache >/dev/null 2>&1 && fc-cache -f >/dev/null 2>&1
  rm -rf "$STATE"
  rmdir -p --ignore-fail-on-non-empty "$(dirname "$STATE")" 2>/dev/null
  ok "Reverted. Your previous setup is back."
}


# ------------------------------------------------------------ capture ---

capture() {
  local entry src dst n=0
  say "Copying current files from $HOME into $SRC ..."
  while IFS= read -r entry; do
    entry="${entry%%#*}"; entry="${entry%"${entry##*[![:space:]]}"}"
    [ -n "$entry" ] || continue
    src="$HOME/$entry"; dst="$SRC/$entry"
    if [ ! -e "$src" ]; then warn "missing: ~/$entry"; continue; fi
    rm -rf "$dst"
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
    find "$dst" -name .git -prune -exec rm -rf {} + 2>/dev/null   # nested clones would become broken submodules
    n=$((n + 1))
  done < "$REPO/files.txt"
  # machine paths -> placeholders (text files only)
  while IFS= read -r -d '' f; do
    is_text "$f" && sed -i "${CAPTURE_SED[@]}" "$f"
  done < <(find "$SRC" -type f -print0)
  ok "$n path(s) captured. Review with git diff, then commit."
}


# --------------------------------------------------------------- main ---

install_all() {
  [ "$(id -u)" -ne 0 ] || { err "Run this as your normal user, not root."; return 1; }
  printf "\nThis installs MasterRC dotfiles: ghostty + fish config, fonts, cursor, wallpapers,\n"
  printf "KDE look, desktop layout + widgets, KWin settings, shortcuts, keyboard layout,\n"
  printf "CLI apps and fish as login shell. Originals are backed up; ${RED}masterrc dotfiles revert${R} undoes it.\n\n"
  ask "Continue?" || { echo "Cancelled."; return 1; }
  mkdir -p "$STATE"
  install_packages
  install_font_fallback
  install_wallpapers
  install_files
  plasma_start
  install_fish_plugins
  command -v fc-cache >/dev/null 2>&1 && fc-cache -f >/dev/null 2>&1
  set_login_shell
  print_status
}

case "${1:-install}" in
  install) install_all ;;
  revert|uninstall) revert ;;
  status)  print_status ;;
  capture) capture ;;
  *) echo "usage: dotfiles.sh [install|revert|status|capture]"; exit 1 ;;
esac
