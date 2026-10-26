#!/usr/bin/env bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"

if [ -x "$GODOT_BIN" ]; then
  exec "$GODOT_BIN" --path "$DIR"
elif command -v godot4 >/dev/null 2>&1; then
  exec godot4 --path "$DIR"
elif command -v godot >/dev/null 2>&1; then
  exec godot --path "$DIR"
else
  echo "Godot nao encontrado, iniciando versao Web..."
  exec "$DIR/jogar_web.sh"
fi
