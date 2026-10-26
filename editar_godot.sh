#!/usr/bin/env bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GODOT_BIN="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"

exec "$GODOT_BIN" --editor --path "$DIR"
