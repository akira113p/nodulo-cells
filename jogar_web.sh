#!/usr/bin/env bash
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORT=8095
echo "=========================================================="
echo " THE OFFICE CELLS (Web Preview + Editor Ao Vivo)"
echo " Abra no navegador: http://localhost:${PORT}/web/index.html"
echo "=========================================================="
cd "$DIR"
python3 -m http.server "$PORT"
