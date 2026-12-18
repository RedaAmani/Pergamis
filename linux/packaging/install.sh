#!/usr/bin/env bash
set -euo pipefail

APP_ID="io.github.redaamani.pergamis"
SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
INSTALL_DIR="$HOME/.local/opt/pergamis"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APPLICATIONS_DIR="$DATA_HOME/applications"
ICONS_DIR="$DATA_HOME/icons/hicolor/512x512/apps"

SOURCE_ICON="$SOURCE_DIR/share/icons/hicolor/512x512/apps/$APP_ID.png"

if [[ ! -x "$SOURCE_DIR/pergamis" ||
      ! -d "$SOURCE_DIR/data" ||
      ! -d "$SOURCE_DIR/lib" ||
      ! -d "$SOURCE_DIR/share" ||
      ! -x "$SOURCE_DIR/uninstall.sh" ||
      ! -f "$SOURCE_ICON" ]]; then
  echo "Erreur : bundle Pergamis incomplet." >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Erreur : Python 3 est nécessaire pour créer le lanceur." >&2
  exit 1
fi

mkdir -p "$(dirname "$INSTALL_DIR")"

if [[ "$SOURCE_DIR" != "$INSTALL_DIR" ]]; then
  mkdir -p "$INSTALL_DIR"
  cp -a "$SOURCE_DIR/pergamis" "$SOURCE_DIR/data" \
        "$SOURCE_DIR/lib" "$SOURCE_DIR/share" \
        "$SOURCE_DIR/uninstall.sh" "$INSTALL_DIR/"
fi

chmod +x "$INSTALL_DIR/pergamis" "$INSTALL_DIR/uninstall.sh"

mkdir -p "$APPLICATIONS_DIR" "$ICONS_DIR"

cp "$SOURCE_ICON" "$ICONS_DIR/$APP_ID.png"

python3 - "$APP_ID" "$INSTALL_DIR/pergamis" \
  "$APPLICATIONS_DIR/$APP_ID.desktop" <<'PYTHON'
import sys
from pathlib import Path

app_id, executable, desktop_path = sys.argv[1:]

def quote_exec(value):
    special = {"\\", '"', "`", "$"}
    return '"' + "".join(
        "\\" + char if char in special else char
        for char in value
    ) + '"'

binary_path = str(Path(executable).resolve())
binary = quote_exec(binary_path)

content = f"""[Desktop Entry]
Version=1.0
Type=Application
Name=Pergamis
Comment=Browse and manage your Calibre-Web library
Exec={binary}
TryExec={binary_path}
Icon={app_id}
Terminal=false
Categories=Office;
StartupNotify=true
StartupWMClass={app_id}
"""

Path(desktop_path).write_text(content, encoding="utf-8")
PYTHON

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APPLICATIONS_DIR" >/dev/null 2>&1 || true
fi

echo "Pergamis a été installé."
echo "Tu peux maintenant le lancer depuis le menu des applications."
