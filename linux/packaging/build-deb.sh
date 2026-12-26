#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: build-deb.sh BUNDLE_DIR OUTPUT_DIR" >&2
  exit 1
fi

BUNDLE_DIR="$(realpath "$1")"
OUTPUT_DIR="$(realpath -m "$2")"
APP_ID="io.github.redaamani.pergamis"
PACKAGE="pergamis"
MAINTAINER="Reda Amani <27923046+RedaAmani@users.noreply.github.com>"

for file in "$BUNDLE_DIR/pergamis" \
            "$BUNDLE_DIR/data" \
            "$BUNDLE_DIR/lib" \
            "$BUNDLE_DIR/share/icons/hicolor/512x512/apps/$APP_ID.png"; do
  if [[ ! -e "$file" ]]; then
    echo "Bundle incomplet : $file" >&2
    exit 1
  fi
done

for command in dpkg-deb dpkg-shlibdeps dpkg readelf; do
  command -v "$command" >/dev/null || {
    echo "Commande manquante : $command" >&2
    exit 1
  }
done

VERSION="$(sed -n -E 's/^version: *([0-9]+\.[0-9]+\.[0-9]+)(\+[0-9]+)?$/\1/p' pubspec.yaml | head -n 1)"
ARCH="$(dpkg --print-architecture)"

if [[ -z "$VERSION" ]]; then
  echo "Version introuvable dans pubspec.yaml." >&2
  exit 1
fi

if [[ "$ARCH" != "amd64" && "$ARCH" != "arm64" ]]; then
  echo "Architecture non prise en charge : $ARCH" >&2
  exit 1
fi

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

ROOT="$WORK_DIR/debian/$PACKAGE"
mkdir -p "$ROOT/opt/pergamis"
mkdir -p "$ROOT/usr/share/applications"
mkdir -p "$ROOT/usr/share/icons/hicolor/512x512/apps"
mkdir -p "$ROOT/usr/bin"
mkdir -p "$ROOT/DEBIAN"
mkdir -p "$OUTPUT_DIR"

cp -a "$BUNDLE_DIR/pergamis" "$BUNDLE_DIR/data" \
      "$BUNDLE_DIR/lib" "$BUNDLE_DIR/share" \
      "$ROOT/opt/pergamis/"

cp "$BUNDLE_DIR/share/icons/hicolor/512x512/apps/$APP_ID.png" \
   "$ROOT/usr/share/icons/hicolor/512x512/apps/$APP_ID.png"

cat > "$ROOT/usr/share/applications/$APP_ID.desktop" <<DESKTOP
[Desktop Entry]
Version=1.0
Type=Application
Name=Pergamis
Comment=Browse and manage your Calibre-Web library
Exec=/opt/pergamis/pergamis
TryExec=/opt/pergamis/pergamis
Icon=$APP_ID
Terminal=false
Categories=Office;
StartupNotify=true
StartupWMClass=$APP_ID
DESKTOP

cat > "$ROOT/usr/bin/pergamis-uninstall" <<'UNINSTALL'
#!/usr/bin/env bash
set -euo pipefail

if ! command -v sudo >/dev/null 2>&1; then
  echo "La commande sudo est nécessaire pour désinstaller Pergamis." >&2
  exit 1
fi

exec sudo apt-get remove pergamis
UNINSTALL

chmod 755 "$ROOT/opt/pergamis/pergamis"
chmod 755 "$ROOT/usr/bin/pergamis-uninstall"

echo "Recherche des fichiers ELF..."
ELF_FILES=()

while IFS= read -r -d '' file; do
  if readelf -h "$file" >/dev/null 2>&1; then
    ELF_FILES+=("-e$file")
  fi
done < <(find "$ROOT/opt/pergamis" -type f -print0)

if [[ ${#ELF_FILES[@]} -eq 0 ]]; then
  echo "Aucun fichier ELF trouvé dans le bundle." >&2
  exit 1
fi

echo "Fichiers ELF détectés : ${#ELF_FILES[@]}"
echo "Préparation du contexte Debian temporaire..."
mkdir -p "$WORK_DIR/debian"

cat > "$WORK_DIR/debian/control" <<CONTROL
Source: pergamis
Section: utils
Priority: optional
Maintainer: $MAINTAINER
Standards-Version: 4.6.0

Package: pergamis
Architecture: any
Description: Desktop companion for Calibre-Web libraries
CONTROL

echo "Préparation du contrôle Debian provisoire..."

cat > "$ROOT/DEBIAN/control" <<CONTROL
Package: $PACKAGE
Version: $VERSION
Architecture: $ARCH
Description: Desktop companion for Calibre-Web libraries
CONTROL

echo "Calcul des dépendances..."

SHLIBS="$(cd "$WORK_DIR" && dpkg-shlibdeps -O \
  -x"$PACKAGE" \
  -l"$ROOT/opt/pergamis/lib" \
  "${ELF_FILES[@]}")"

DEPENDS="$(printf '%s\n' "$SHLIBS" |
  sed -n 's/^shlibs:Depends=//p')"

if [[ -z "$DEPENDS" ]]; then
  echo "Impossible de déterminer les dépendances du paquet." >&2
  exit 1
fi

INSTALLED_SIZE="$(du -sk "$ROOT" | cut -f1)"

cat > "$ROOT/DEBIAN/control" <<CONTROL
Package: $PACKAGE
Version: $VERSION
Section: utils
Priority: optional
Architecture: $ARCH
Maintainer: $MAINTAINER
Homepage: https://github.com/RedaAmani/Pergamis
Installed-Size: $INSTALLED_SIZE
Depends: $DEPENDS
Description: Desktop companion for Calibre-Web libraries
 Pergamis provides desktop access to Calibre-Web libraries.
CONTROL

OUTPUT="$OUTPUT_DIR/pergamis-linux-$ARCH.deb"

dpkg-deb --build --root-owner-group "$ROOT" "$OUTPUT"

echo "Paquet créé : $OUTPUT"
echo "Architecture : $ARCH"
echo "Version : $VERSION"
echo "Dépendances : $DEPENDS"
