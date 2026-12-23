#!/usr/bin/env bash
# FRG_ENHANCED — prepara la versione nuova (GPL-3.0).
#
# Raccoglie i file di novita/ in una voce nuova in cima a CHANGELOG.md, li cancella e scrive il numero in VERSION e
# in bridge/pom.xml. Si usa in una PR apposta, quando serve uno zip da provare: unita quella, la CI «Pacchetto»
# costruisce lo zip.
#
# Uso, dalla radice del repository:
#   strumenti/nuova-versione.sh                  l'alpha successiva (0.7.0-alpha.50 → 0.7.0-alpha.51)
#   strumenti/nuova-versione.sh 0.8.0-alpha.1    un numero scelto, per esempio a un cambio di fase
set -euo pipefail
cd "$(dirname "$0")/.."

vecchia="$(tr -d '[:space:]' < VERSION)"
nuova="${1:-${vecchia%.*}.$((${vecchia##*.} + 1))}"
[[ "$nuova" =~ ^[0-9]+\.[0-9]+\.[0-9]+-alpha\.[0-9]+$ ]] || { echo "Numero di versione non valido: $nuova"; exit 1; }
[ "$nuova" != "$vecchia" ] || { echo "La versione è già $nuova"; exit 1; }
[ "$(grep -c "<version>$vecchia</version>" bridge/pom.xml)" = 1 ] ||
  { echo "bridge/pom.xml non ha la versione $vecchia di VERSION"; exit 1; }

file=()
for f in novita/*.md; do
  [ "$f" = novita/README.md ] || [ ! -f "$f" ] || file+=("$f")
done
[ ${#file[@]} -gt 0 ] || { echo "Nessuna novità in novita/: non c'è niente da far uscire"; exit 1; }

voce="$(mktemp)"
trap 'rm -f "$voce"' EXIT
{
  echo "## $nuova — $(TZ=Europe/Rome date +%d/%m/%Y)"
  echo
  for f in "${file[@]}"; do cat "$f"; echo; done
} > "$voce"

# La voce nuova va prima della prima versione già scritta
riga="$(grep -n -m1 '^## ' CHANGELOG.md | cut -d: -f1)"
sed -i "$((riga - 1))r $voce" CHANGELOG.md
echo "$nuova" > VERSION
sed -i "s|<version>$vecchia</version>|<version>$nuova</version>|" bridge/pom.xml
rm "${file[@]}"
echo "$vecchia → $nuova, novità raccolte: ${file[*]}"
