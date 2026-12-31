#!/usr/bin/env bash
# Garantit un Python avec Blender (module bpy) et Pillow, et affiche son chemin sur stdout.
set -euo pipefail
venv="${GAME_TOOLS_DIR:-$HOME/.game-tools}/blender"
py="$venv/bin/python"
if ! "$py" -c 'import bpy, PIL' >/dev/null 2>&1; then
  # Chaque version de bpy n'accepte qu'une version précise de Python (5.3 : 3.13).
  base=$(command -v python3.13) || { echo "Python 3.13 requis pour bpy 5.3" >&2; exit 1; }
  "$base" -m venv "$venv"
  "$py" -m pip install -q 'bpy==5.3.*' pillow >&2
fi
echo "$py"
