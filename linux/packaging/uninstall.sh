#!/usr/bin/env bash
set -euo pipefail

APP_ID="io.github.redaamani.pergamis"
INSTALL_DIR="$HOME/.local/opt/pergamis"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"

rm -f "$DATA_HOME/applications/$APP_ID.desktop"
rm -f "$DATA_HOME/icons/hicolor/512x512/apps/$APP_ID.png"
rm -rf "$INSTALL_DIR"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 || true
fi

echo "Pergamis a été désinstallé."
