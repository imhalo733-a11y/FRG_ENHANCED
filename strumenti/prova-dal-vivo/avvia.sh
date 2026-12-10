#!/usr/bin/env bash
# FRG_ENHANCED — prova dal vivo del client (strumento di sviluppo, GPL-3.0).
#
# Prepara tutto ciò che serve a passi.mjs per guidare il client Godot come un giocatore:
#   1. scarica Godot (la stessa versione della CI) se manca;
#   2. installa le dipendenze fissate di questa cartella (Godot MCP Runtime e il client MCP);
#   3. copia client/ in una cartella temporanea e la importa: il server MCP aggiunge per un momento
#      un proprio autoload al progetto e scrive le foto in .mcp/, quindi non lavora mai sul repository;
#   4. avvia il ponte con seme fisso (partita ripetibile) e aspetta che sia in ascolto.
#
# Non fa parte del gioco né della CI. Serve nel cloud Linux, con Java 17, Node 20+ e xvfb-run.
# Uso, dalla radice del repository:
#   strumenti/prova-dal-vivo/avvia.sh            # ponte con --seme 7
#   PONTE_ARGS="--seme 7 --avversari 3" strumenti/prova-dal-vivo/avvia.sh
# Poi: xvfb-run -a -s "-screen 0 1920x1080x24" node strumenti/prova-dal-vivo/passi.mjs passi.json
# Forge deve essere già compilato (docs/PIPELINE_SVILUPPO.md, «Forge come submodule»).
set -euo pipefail

QUI="$(cd "$(dirname "$0")" && pwd)"
RADICE="$(cd "$QUI/../.." && pwd)"
LAVORO="${FRG_PROVA_DIR:-/tmp/frg-prova}"
GODOT_VERSIONE="$(grep -E '^\s*GODOT_VERSIONE:' "$RADICE/.github/workflows/verifica.yml" | head -1 | sed -E 's/.*"(.*)".*/\1/')"
GODOT="$LAVORO/godot/Godot_v${GODOT_VERSIONE}_linux.x86_64"
PONTE_ARGS="${PONTE_ARGS:---seme 7}"

mkdir -p "$LAVORO/godot"

if [ ! -x "$GODOT" ]; then
  echo "[prova] scarico Godot $GODOT_VERSIONE"
  curl -sSL -o "$LAVORO/godot.zip" "https://github.com/godotengine/godot/releases/download/${GODOT_VERSIONE}/Godot_v${GODOT_VERSIONE}_linux.x86_64.zip"
  unzip -q -o "$LAVORO/godot.zip" -d "$LAVORO/godot"
  rm "$LAVORO/godot.zip"
fi

echo "[prova] dipendenze fissate (npm ci)"
(cd "$QUI" && npm ci --no-audit --no-fund --silent)

echo "[prova] copia del client in $LAVORO/client"
rm -rf "$LAVORO/client"
cp -r "$RADICE/client" "$LAVORO/client"
rm -rf "$LAVORO/client/.godot"
timeout 300 "$GODOT" --headless --path "$LAVORO/client" --import > "$LAVORO/import.log" 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error" "$LAVORO/import.log"; then
  echo "[prova] errori negli script del client: vedi $LAVORO/import.log" >&2
  exit 1
fi

echo "[prova] avvio del ponte ($PONTE_ARGS), registro in $LAVORO/ponte.log"
# Ferma il ponte di una prova precedente (gruppo di processi salvato in ponte.pid).
if [ -f "$LAVORO/ponte.pid" ]; then
  kill -- "-$(cat "$LAVORO/ponte.pid")" 2>/dev/null || true
  sleep 2
fi
rm -f "$LAVORO/ponte.log"
(cd "$RADICE/bridge"; setsid nohup ../mvnw -B -q compile exec:java -Dexec.args="$PONTE_ARGS --attesa-client 1200" < /dev/null > "$LAVORO/ponte.log" 2>&1 & echo $! > "$LAVORO/ponte.pid")
for _ in $(seq 1 120); do
  if grep -q "In ascolto" "$LAVORO/ponte.log" 2>/dev/null; then
    echo "[prova] pronto. GODOT_PATH=$GODOT"
    exit 0
  fi
  sleep 1
done
echo "[prova] il ponte non risponde: vedi $LAVORO/ponte.log" >&2
exit 1
