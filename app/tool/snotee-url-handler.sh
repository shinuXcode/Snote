#!/usr/bin/env sh
set -eu
APP_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
APP="$APP_DIR/snote"
if [ ! -x "$APP" ]; then
  echo "Snotee executable not found at: $APP" >&2
  exit 1
fi
exec "$APP" "$@"
