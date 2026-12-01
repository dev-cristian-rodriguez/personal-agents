#!/usr/bin/env bash
# Congela a Jerry: crea el freno general (stop-all), no-push y TODOS los interruptores *-off que usa el código.
# Se puede correr las veces que quieras; instalar.sh lo corre siempre antes de copiar código.
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ST="$HOME/pipeline/state"
mkdir -p "$ST"

touch "$ST/stop-all" "$ST/no-push" "$ST/rescate-dry"
echo "$(date -Is) congelado por congelar.sh" > "$ST/stop-all.motivo"

grep -rhoE '(state/|_st\(")[a-z0-9-]+-off' "$SRC/pipeline" "$SRC/hermes" "$SRC/bin" \
  | sed -E 's/^(state\/|_st\(")//' | sort -u \
  | while read -r f; do touch "$ST/$f"; done

echo "Jerry congelado: $(ls "$ST" | grep -c -- '-off$') interruptores *-off + stop-all + no-push en $ST"
