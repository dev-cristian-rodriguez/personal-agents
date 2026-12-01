#!/usr/bin/env bash
# Instala esta copia de Jerry en el usuario actual, CONGELADA.
#   1. Congela primero (congelar.sh), así nada de lo copiado puede actuar.
#   2. Copia el código a donde Jerry lo espera: ~/pipeline, ~/.hermes/scripts, ~/.hermes/skills, ~/.local/bin.
#
# NO toca: ~/.hermes/config.yaml, SOUL.md, los crons de Hermes ni systemd (ningún timer se instala ni se activa).
# Uso:  cd ~/jerry-src && git pull && ./instalar.sh
set -euo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command -v rsync >/dev/null || { echo "Falta rsync (apt install rsync)"; exit 1; }
if [ "$(id -un)" = "root" ]; then
  echo "AVISO: estás como root. Jerry espera correr como el usuario 'hermes' (rutas /home/hermes)."
  read -r -p "¿Seguir igual? [s/N] " r; [ "$r" = "s" ] || exit 1
elif [ "$HOME" != "/home/hermes" ]; then
  echo "AVISO: tu HOME es $HOME; el código de Jerry tiene rutas fijas a /home/hermes."
fi

"$SRC/congelar.sh"

mkdir -p ~/pipeline ~/.hermes/scripts ~/.hermes/skills ~/.local/bin
rsync -a --exclude 'state/' "$SRC/pipeline/"       ~/pipeline/
rsync -a                    "$SRC/hermes/scripts/" ~/.hermes/scripts/
rsync -a                    "$SRC/hermes/skills/"  ~/.hermes/skills/
rsync -a                    "$SRC/bin/"            ~/.local/bin/

echo
echo "Instalado y congelado."
echo "No se copiaron (decídelo tú): hermes/config.yaml, hermes/SOUL.md, hermes/cron-jobs.json, systemd/"
echo "Siguiente: ~/pipeline/pruebas/correr.sh  y  ~/pipeline/fischer estado"
