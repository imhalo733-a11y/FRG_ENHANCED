#!/usr/bin/env bash
# FRG_ENHANCED — controllo dei colori del client (Issue #54, GPL-3.0).
#
# I colori dell'interfaccia si scrivono solo in client/script/stile.gd, quelli del mana solo in
# client/script/mana.gd. Questo controllo, che gira nella CI «Verifica», fallisce se uno script del client
# scrive un colore a mano altrove:
#   Color("#...") / Color("nome")   colore scritto come testo
#   Color(0.1, ...)                 colore scritto con i numeri
#   Color8(...), Color.html(...), Color.from_...(...), Color.hex(...)
# Restano ammessi i colori già pronti di Godot (Color.TRANSPARENT, Color.GRAY...) e i colori presi
# da stile.gd con una trasparenza diversa, per esempio Color(Stile.NERO, 0.55).
# Nessuna eccezione: oggi i colori fuori posto sono zero e devono restare zero.
# Uso, dalla radice del repository: strumenti/controlla-colori.sh
set -euo pipefail

RADICE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RADICE"

trovati="$(grep -rnE --include='*.gd' --include='*.tscn' --include='*.tres' \
  'Color\(\s*"|Color\(\s*[0-9.]|Color8\(|Color\.(html|from_|hex)' client \
  | grep -vE '^client/script/(stile|mana)\.gd:' || true)"

if [ -n "$trovati" ]; then
  echo "Colori scritti a mano fuori da client/script/stile.gd e client/script/mana.gd:"
  echo "$trovati"
  echo
  echo "Aggiungi il colore a stile.gd (o a mana.gd se dipende dal mana) con un nome che dica a cosa serve,"
  echo "e usa Stile.NOME nello script."
  exit 1
fi
echo "Colori del client: tutti in stile.gd e mana.gd."
