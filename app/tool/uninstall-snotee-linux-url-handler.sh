#!/usr/bin/env sh
set -eu
APPLICATIONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
rm -f "$APPLICATIONS_DIR/snotee-url-handler.desktop"
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPLICATIONS_DIR" >/dev/null 2>&1 || true
fi
echo "Removed Snotee's URL-handler desktop entry. Select another handler if one was previously configured."
