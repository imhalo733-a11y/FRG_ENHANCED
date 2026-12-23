#!/usr/bin/env bash
# FRG_ENHANCED — prova della memoria che il gioco dà a Java (client/script/avvio_ponte.gd, docs/PACCHETTO.md). GPL-3.0.
#
# Apre il client come se fosse il pacchetto, con il vero ponte.cfg ma un finto Java che scrive gli argomenti ricevuti
# ed esce. Per ogni PC finto controlla che a Java arrivi il limite giusto, e nessun segnaposto rimasto tale e quale.
# Uso: GODOT=/percorso/godot strumenti/pacchetto/prova-memoria.sh   (dopo «godot --import»)
set -euo pipefail
: "${GODOT:?Imposta GODOT con il percorso di Godot per Linux}"
RADICE="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/gioco/runtime/bin"
cp "$RADICE/strumenti/pacchetto/ponte.cfg" "$T/gioco/"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "%s/argomenti.txt"\n' "$T" > "$T/gioco/runtime/bin/javaw.exe"
chmod +x "$T/gioco/runtime/bin/javaw.exe"
errori=0

# prova MEMORIA_DEL_PC(MB, vuoto = quella vera) LIMITE_ATTESO(espressione regolare)
prova() {
  local codice=0
  rm -f "$T/argomenti.txt"
  timeout 60 "$GODOT" --headless --path "$RADICE/client" -- --prova "--pacchetto=$T" \
    ${1:+"--prova-memoria=$1"} > "$T/esce.txt" 2>&1 || codice=$?
  if [ "$codice" = 3 ] && grep -qxE -- "-Xmx($2)m" "$T/argomenti.txt" && ! grep -q "[{}]" "$T/argomenti.txt" \
      && ! grep -E "SCRIPT ERROR|Parse Error" "$T/esce.txt"; then
    echo "memoria: PC da ${1:-«questo»} MB, $(head -n 1 "$T/argomenti.txt") OK"
  else
    echo "memoria: PC da ${1:-«questo»} MB FALLITA (codice $codice)"; cat "$T/esce.txt" "$T/argomenti.txt" || true; errori=1
  fi
}

prova 3500 900      # portatile da 4 GB, meno la parte che tiene la scheda video
prova 6000 1500
prova 16000 2048
prova 0 1200        # il sistema non dice quanta memoria ha
prova "" "9[0-9][0-9]|1[0-9]{3}|20[0-4][0-9]"
exit "$errori"
