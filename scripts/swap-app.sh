#!/bin/bash
# Troca o app em DESTINO pelo de ORIGEM. Em qualquer falha ou interrupção, o destino continua com um app inteiro.
# Uso: swap-app.sh ORIGEM DESTINO
set -euo pipefail
SOURCE="$1"
DEST="$2"
FOLDER="$(dirname "$DEST")"
NAME="$(basename "$DEST" .app)"
NEW="$FOLDER/.$NAME-novo.app"
OLD="$FOLDER/.$NAME-anterior.app"

# A versão anterior só é apagada quando já há um app no destino.
tidy() {
  if [ ! -e "$DEST" ] && [ -e "$OLD" ]; then mv "$OLD" "$DEST"; fi
  if [ -e "$DEST" ]; then rm -rf "$OLD"; fi
  rm -rf "$NEW"
}
trap tidy EXIT
trap 'exit 130' INT TERM HUP

tidy # sobras de uma troca interrompida à força
ditto "$SOURCE" "$NEW"
if [ -e "$DEST" ]; then mv "$DEST" "$OLD"; fi
mv "$NEW" "$DEST"
