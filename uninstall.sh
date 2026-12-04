#!/bin/bash
RED='\e[31m'
R='\e[0m'

if [ "$(id -u)" -eq 0 ] || [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *com.termux* ]]; then
    sudo=""
else
    sudo="sudo"
fi

if [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *com.termux* ]]; then
    MASTERRC_TARGET="${PREFIX:-/data/data/com.termux/files/usr}/bin/masterrc"
else
    MASTERRC_TARGET="/usr/bin/masterrc"
fi

printf "${RED}"
echo "Are you sure you want to uninstall MasterRC? (yes/no)"
# read from the terminal, so it also works with "curl ... | bash" (stdin is the script there)
read -r response </dev/tty
if [[ "$response" != "yes" ]]; then
    printf "${R}"
    echo "Uninstall cancelled."
    echo
    printf "${RED}"
    echo "How dare you even think about it? >:("
    echo
    echo
    sleep 3
    echo "Die!"
    sleep 1
    printf "${R}"
    exit 1
else
    echo
    echo
    echo "why? D:"
    echo
    echo
    sleep 2
fi

echo "              ----------------"
echo "Uninstalling MasterRC..."
echo

# Remove ~/.bash_custom
if [ -f ~/.bash_custom ]; then
    rm ~/.bash_custom
    echo "~/.bash_custom removed"
else
    echo "~/.bash_custom does not exist"
fi

# Remove the source line from ~/.bashrc
BASHRC_FILE="$HOME/.bashrc"
SOURCE_LINE='[ -f "$HOME/.bash_custom" ] && source "$HOME/.bash_custom"'

if [ -f "$BASHRC_FILE" ]; then
    if grep -qF "$SOURCE_LINE" "$BASHRC_FILE"; then
        grep -vF "$SOURCE_LINE" "$BASHRC_FILE" > "$BASHRC_FILE.tmp" && cat "$BASHRC_FILE.tmp" > "$BASHRC_FILE" && rm -f "$BASHRC_FILE.tmp"
        echo "Removed source line from ~/.bashrc"
    else
        echo "Source line not found in ~/.bashrc"
    fi
else
    echo "~/.bashrc does not exist"
fi

# Remove the masterrc command itself
if [ -f "$MASTERRC_TARGET" ]; then
    $sudo rm -f "$MASTERRC_TARGET"
    echo "$MASTERRC_TARGET removed"
else
    echo "$MASTERRC_TARGET does not exist"
fi

echo
printf "${R}\nUninstalled MasterRC. Last note from the script:\n\n ${RED}I hope it was worth it...${R}\n\n"
