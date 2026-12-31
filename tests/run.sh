#!/usr/bin/env bash
# Lance tous les tests en parallèle. Code de sortie non nul au premier fichier en échec.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$(tool/setup-godot.sh)}"
"$GODOT" --headless --path . --import >/dev/null 2>&1
out="$(mktemp -d)"
pids=()
for t in tests/test_*.gd; do
  timeout 90 "$GODOT" --headless --path . -s "$t" >"$out/$(basename "$t").log" 2>&1 &
  pids+=("$!:$out/$(basename "$t").log")
done
status=0
for p in "${pids[@]}"; do
  wait "${p%%:*}" || status=1
  grep -v '^Godot Engine\|^$' "${p#*:}"
  # Une erreur de script interrompt la fonction sans changer le code de sortie.
  grep -q 'SCRIPT ERROR' "${p#*:}" && status=1
done
rm -rf "$out"
[ $status = 0 ] && echo "TOUT EST VERT" || echo "ÉCHEC"
exit $status
