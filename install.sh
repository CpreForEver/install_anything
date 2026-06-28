#!/usr/bin/env bash
# install.sh — Install ia (install_anything) to ~/.local/bin/
# Usage: bash install.sh

set -euo pipefail

INSTALL_DIR="$HOME/.local/bin"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Installing ia (install_anything)..."

# Ensure ~/.local/bin exists and is in PATH
mkdir -p "$INSTALL_DIR"

if [[ ":$PATH:" != *":$INSTALL_DIR:"* ]]; then
    echo "Adding $INSTALL_DIR to PATH..."
    # Detect shell config file
    if [[ -n "${BASH_VERSION:-}" ]]; then
        shell_rc="$HOME/.bashrc"
    elif [[ -n "${ZSH_VERSION:-}" ]]; then
        shell_rc="$HOME/.zshrc"
    else
        shell_rc="$HOME/.bashrc"
    fi

    if ! grep -qF "$INSTALL_DIR" "$shell_rc" 2>/dev/null; then
        echo "export PATH=\"$INSTALL_DIR:\$PATH\"" >> "$shell_rc"
        echo "Added PATH entry to $shell_rc"
    else
        echo "PATH already contains $INSTALL_DIR"
    fi
fi

# Copy ia to ~/.local/bin
cp "$SCRIPT_DIR/ia" "$INSTALL_DIR/ia"
chmod +x "$INSTALL_DIR/ia"

echo ""
echo "Done! ia is installed at $INSTALL_DIR/ia"
echo "Run it with: ia <AppImage|deb|rpm|snap|flatpak|tarball|URL|package-name>"
echo ""
echo "Note: You may need to restart your terminal or run:"
echo "  export PATH=\"$INSTALL_DIR:\$PATH\""
