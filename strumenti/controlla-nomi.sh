#!/usr/bin/env bash
# FRG_ENHANCED — controllo dei nomi chiamati da un file all'altro del client (GPL-3.0).
#
# Il tavolo è diviso in pezzi che si chiamano fra loro (tavolo.voli._alone, voli.x()). Se il nome dopo il punto non
# esiste, Godot non lo segnala all'importazione: l'errore salta fuori solo quando quella riga viene eseguita, cioè
# giocando. Qui si accendono i suoi avvisi «unsafe» su una copia del client e si tengono solo quelli che riguardano
# le nostre classi (class_name): gli altri (Variant, InputEvent, Node...) sono normali.
# Uso, dalla radice del repository, con il client già importato: GODOT=godot strumenti/controlla-nomi.sh
set -euo pipefail

GODOT="${GODOT:-godot}"
RADICE="$(cd "$(dirname "$0")/.." && pwd)"
COPIA="$(mktemp -d)"
trap 'rm -rf "$COPIA"' EXIT

if [ ! -f "$RADICE/client/.godot/global_script_class_cache.cfg" ]; then
  echo "Il client non è importato: prima $GODOT --headless --path client --import"
  exit 1
fi
cp -r "$RADICE/client" "$COPIA/client"
cd "$COPIA/client"
if grep -q '^\[debug\]' project.godot; then
  echo "project.godot ha già una sezione [debug]: aggiornare strumenti/controlla-nomi.sh"
  exit 1
fi
printf '\n[debug]\n\ngdscript/warnings/enable=true\ngdscript/warnings/unsafe_property_access=2\ngdscript/warnings/unsafe_method_access=2\n' >> project.godot

export GODOT
find script -name '*.gd' -print0 | sort -z | xargs -0 -P "$(nproc)" -I{} sh -c \
  'timeout 60 "$GODOT" --headless --path . --check-only -s "$1" > "$1.esito" 2>&1 || true' _ {}

# Gli avvisi normali ci sono sempre: se non ce n'è nemmeno uno, Godot non ha controllato niente
if ! grep -rqh --include='*.esito' 'is not present on the inferred type' script; then
  echo "Godot non ha dato nessun avviso: il controllo dei nomi non sta funzionando."
  exit 1
fi
classi="$(grep -rhoE --include='*.gd' '^class_name +[A-Za-z0-9_]+' script | awk '{print $2}' | sort -u | paste -sd '|' -)"
trovati="$(grep -rhE -A1 --include='*.esito' "inferred type \"($classi)\"" script | grep -v '^--' | paste - - | sed -E 's/\s+/ /g' | sort -u || true)"
if [ -n "$trovati" ]; then
  echo "Nomi che non esistono nella classe a cui sono chiesti (dopo uno spostamento manca il pezzo, per esempio tavolo.voli.x):"
  echo "$trovati"
  exit 1
fi
echo "Nomi chiamati fra i file del client: tutti esistenti."
