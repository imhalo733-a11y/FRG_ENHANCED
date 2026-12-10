#!/usr/bin/env bash
# FRG_ENHANCED — controllo delle misure scritte a mano nel client (Issue #54 e #68, GPL-3.0).
#
# Taglie dei caratteri e raggi degli angoli si scrivono in client/script/stile.gd (Stile.TESTO_S,
# Stile.RAGGIO...). Questo controllo, nella CI «Verifica», conta le righe che li scrivono ancora come
# numero fuori da stile.gd:
#   add_theme_font_size_override("font_size", 13)     taglia scritta a mano
#   set_corner_radius_all(14)                          raggio scritto a mano
# All'avvio della Fase 8 erano MASSIMO righe: il numero può solo scendere. Ogni PR che passa una
# schermata allo stile «Tavolo di casa» le converte e abbassa MASSIMO; alla fine della Fase 8 deve
# essere 0, come per i colori (strumenti/controlla-colori.sh).
# Uso, dalla radice del repository: strumenti/controlla-misure.sh
set -euo pipefail

MASSIMO=34

RADICE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RADICE"

trovati="$(grep -rnE --include='*.gd' \
  '"font_size",\s*[0-9]|set_corner_radius_all\(\s*[0-9]|corner_radius_[a-z_]+\s*=\s*[0-9]|default_font_size\s*=\s*[0-9]' client \
  | grep -vE '^client/script/stile\.gd:' || true)"
quanti=0
[ -n "$trovati" ] && quanti=$(printf '%s\n' "$trovati" | wc -l)

if [ "$quanti" -gt "$MASSIMO" ]; then
  echo "Misure scritte a mano fuori da client/script/stile.gd: $quanti righe, il massimo è $MASSIMO."
  echo "$trovati"
  echo
  echo "Usa una taglia o un raggio di stile.gd (Stile.TESTO_S, Stile.RAGGIO...). Se manca, aggiungilo lì"
  echo "con un nome che dica a cosa serve e annotalo in docs/STILE_GRAFICO.md."
  exit 1
fi
if [ "$quanti" -lt "$MASSIMO" ]; then
  echo "Misure scritte a mano: $quanti righe, sotto il massimo di $MASSIMO. Abbassa MASSIMO a $quanti in questo file."
  exit 1
fi
echo "Misure scritte a mano fuori da stile.gd: $quanti righe (massimo $MASSIMO, deve solo scendere fino a 0)."
