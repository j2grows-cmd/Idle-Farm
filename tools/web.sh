#!/usr/bin/env bash
# Builds the game for the web and serves it on port 8060.
#   bash tools/web.sh            build, then serve
#   bash tools/web.sh --build    build only
#   bash tools/web.sh --serve    serve the last build
set -euo pipefail
cd "$(dirname "$0")/.."

PORT="${PORT:-8060}"
GODOT="${GODOT:-$HOME/.local/godot/godot}"
MODE="${1:-all}"

if [ "$MODE" != "--serve" ]; then
  [ -x "$GODOT" ] || bash tools/setup_godot.sh
  echo "==> Importing assets..."
  "$GODOT" --headless --path . --import >/dev/null 2>&1 || true
  echo "==> Exporting web build to build/web/ ..."
  mkdir -p build/web
  rm -f build/web/index.pck
  "$GODOT" --headless --path . --export-release "Web" build/web/index.html 2>&1 \
    | grep -vE "^$|savepack|ObjectDB instances leaked|resources still in use|at: (cleanup|clear)" || true
  [ -f build/web/index.pck ] || { echo "Web export failed."; exit 1; }
fi

if [ "$MODE" != "--build" ]; then
  exec python3 tools/serve_web.py --port "$PORT" --dir build/web
fi
