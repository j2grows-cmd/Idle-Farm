#!/usr/bin/env bash
# Installs Godot 4.3 (headless-capable Linux build) and its Web export template.
# Safe to run more than once. Used by the Codespaces dev container.
set -euo pipefail

VERSION="4.3"
TAG="${VERSION}-stable"
GODOT_DIR="$HOME/.local/godot"
GODOT_BIN="$GODOT_DIR/godot"
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${VERSION}.stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/${TAG}"

mkdir -p "$GODOT_DIR" "$TEMPLATE_DIR" "$HOME/.local/bin"

if [ ! -x "$GODOT_BIN" ]; then
  echo "==> Downloading Godot ${TAG}..."
  curl -fsSL -o "$GODOT_DIR/godot.zip" "${BASE_URL}/Godot_v${TAG}_linux.x86_64.zip"
  python3 -c "import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$GODOT_DIR/godot.zip" "$GODOT_DIR"
  mv "$GODOT_DIR/Godot_v${TAG}_linux.x86_64" "$GODOT_BIN"
  chmod +x "$GODOT_BIN"
  rm "$GODOT_DIR/godot.zip"
fi
ln -sf "$GODOT_BIN" "$HOME/.local/bin/godot"

if [ ! -f "$TEMPLATE_DIR/web_nothreads_release.zip" ]; then
  echo "==> Downloading export templates (about 1 GB, kept only the Web ones)..."
  TMP="$(mktemp -d)"
  curl -fsSL -o "$TMP/templates.tpz" "${BASE_URL}/Godot_v${TAG}_export_templates.tpz"
  python3 - "$TMP/templates.tpz" "$TEMPLATE_DIR" <<'PY'
import sys, zipfile, os
src, dst = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(src) as z:
    for name in z.namelist():
        base = os.path.basename(name)
        if base in ("version.txt", "web_nothreads_release.zip", "web_nothreads_debug.zip"):
            with z.open(name) as f, open(os.path.join(dst, base), "wb") as out:
                out.write(f.read())
            print("    extracted", base)
PY
  rm -rf "$TMP"
fi

echo "==> Godot ready: $("$GODOT_BIN" --version 2>/dev/null | tail -1)"
