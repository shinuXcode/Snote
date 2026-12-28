#!/usr/bin/env sh
set -eu
APP_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
HANDLER="$APP_DIR/snotee-url-handler.sh"
if [ ! -x "$APP_DIR/snote" ] || [ ! -f "$HANDLER" ]; then
  echo "Run this installer from the extracted Snotee bundle directory." >&2
  exit 1
fi
APP_DIR_ESCAPED="$(printf '%s' "$HANDLER" | sed 's/\\/\\\\/g; s/"/\\"/g')"
APPlications_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$APPlications_DIR"
cat > "$APPlications_DIR/snotee-url-handler.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Snotee URL Handler
Exec="$APP_DIR_ESCAPED" %u
Terminal=false
NoDisplay=true
MimeType=x-scheme-handler/snotee;
EOF
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPlications_DIR" >/dev/null 2>&1 || true
fi
if command -v xdg-mime >/dev/null 2>&1; then
  xdg-mime default snotee-url-handler.desktop x-scheme-handler/snotee
else
  echo "Installed desktop entry. Install xdg-utils and run: xdg-mime default snotee-url-handler.desktop x-scheme-handler/snotee"
fi
echo "Snotee URL handler installed for this user."
