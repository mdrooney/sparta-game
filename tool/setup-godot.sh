#!/usr/bin/env bash
# Garantit Godot 4 et affiche le chemin de l'exécutable sur stdout (logs sur stderr).
set -euo pipefail
version="${GODOT_VERSION:-4.8-stable}"
if [ -n "${GODOT_BIN:-}" ]; then echo "$GODOT_BIN"; exit; fi
if command -v godot >/dev/null; then command -v godot; exit; fi

dir="${GAME_TOOLS_DIR:-$HOME/.game-tools}/godot"
bin="$dir/Godot_v${version}_linux.x86_64"
if [ ! -x "$bin" ]; then
  if [ "$(uname -s)-$(uname -m)" != Linux-x86_64 ]; then
    echo "Installe Godot $version : https://godotengine.org/download" >&2; exit 1
  fi
  mkdir -p "$dir"
  tmp=$(mktemp -d "$dir/dl.XXXX"); trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/g.zip" \
    "https://github.com/godotengine/godot/releases/download/$version/Godot_v${version}_linux.x86_64.zip"
  python3 -m zipfile -e "$tmp/g.zip" "$tmp"
  chmod +x "$tmp/$(basename "$bin")"
  mv "$tmp/$(basename "$bin")" "$bin"
fi
echo "$bin"
