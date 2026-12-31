#!/usr/bin/env bash
# Parties du bot en parallèle : tools/balance.sh "idle average good" 1-2 [options du bot]. 55 s au plus par processus.
cd "$(dirname "$0")/.."; G="$(tool/setup-godot.sh)"; out=$(mktemp -d); styles=$1; seeds=$2; shift 2
[ -d .godot ] || "$G" --headless --path . --import >/dev/null 2>&1
err=$("$G" --headless --path . --check-only -s src/debug/bot.gd 2>&1 | grep -A1 "SCRIPT ERROR"); [ -n "$err" ] && { echo "$err"; exit 1; }
for st in $styles; do for s in $(seq ${seeds%-*} ${seeds#*-}); do
  while [ "$(jobs -rp | wc -l)" -ge 4 ]; do wait -n; done
  timeout ${LIMIT:-55} "$G" --headless --path . -s tools/bot_run.gd -- style=$st seeds=$s-$s "$@" >"$out/$st-$s" 2>&1 &
done; done; wait
for f in "$out"/*; do grep -v '^Godot\|^$' "$f" | head -12; [ -s "$f" ] || echo "$f : rien"; done; rm -rf "$out"
