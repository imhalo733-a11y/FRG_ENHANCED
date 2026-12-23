#!/usr/bin/env bash
# FRG_ENHANCED — prepara il pacchetto «clicchi e giochi» per Windows, tranne Java (docs/PACCHETTO.md). GPL-3.0.
#
# Gira su Linux (CI «Pacchetto», job «prepara»). Mette in USCITA/FRG_ENHANCED-<versione>/:
#   GIOCA.exe            Godot ufficiale per Windows (GODOT_WINDOWS), firmato: Smart App Control lo lascia partire
#   GIOCA.pck            il client esportato (grafica, suoni, caratteri): Godot lo apre perché ha il suo stesso nome
#   LEGGIMI.txt IDEE.txt per chi prova il gioco
#   registri/            vuota: la riempiono il ponte e il client
#   gioco/ponte.cfg      come GIOCA.exe avvia il ponte (client/script/avvio_ponte.gd)
#   gioco/ponte/         il ponte e tutte le sue librerie, Forge compreso
#   gioco/forge/         i dati di Forge che il ponte usa (strumenti/pacchetto/dati_forge.py)
#   gioco/LICENZE/       licenze e provenienza di ogni parte
#   gioco/runtime/       Java 17 ridotto per Windows, con java.exe e javaw.exe firmati (runtime.sh)
# e accanto lo zip da consegnare, USCITA/FRG_ENHANCED-<versione>-windows.zip (comprimi.py).
#
# Prerequisiti: moduli di Forge già installati nel repository Maven locale (come per il ponte), GODOT con il percorso
# di Godot 4.7.1 per Linux (esporta il gioco, senza modelli di esportazione) e GODOT_WINDOWS con il percorso di
# Godot_v4.7.1-stable_win64.exe ufficiale, firmato dagli autori di Godot (non va modificato: la firma si romperebbe).
# FRG_GIORNI: per quanti giorni funziona lo zip, compreso l'ultimo (predefinito 7, massimo 60; client/script/scadenza.gd).
# I JDK Temurin per Java li scarica runtime.sh (in JDK_CACHE, predefinita ~/.cache/frg-temurin).
# Uso, dalla radice del repository:
#   GODOT=/percorso/godot GODOT_WINDOWS=/percorso/Godot_v4.7.1-stable_win64.exe strumenti/pacchetto/prepara.sh USCITA
set -euo pipefail

RADICE="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$RADICE"
USCITA="${1:?Uso: prepara.sh CARTELLA_USCITA}"
: "${GODOT:?Imposta GODOT con il percorso di Godot 4.7.1 per Linux}"
: "${GODOT_WINDOWS:?Imposta GODOT_WINDOWS con il percorso di Godot_v4.7.1-stable_win64.exe ufficiale}"
MVN="${MVN:-$RADICE/mvnw}"
QUI="$RADICE/strumenti/pacchetto"
VERSIONE="$(tr -d '[:space:]' < VERSION)"
NOME="FRG_ENHANCED-$VERSIONE"
P="$(mkdir -p "$USCITA" && cd "$USCITA" && pwd)/$NOME"
COMMIT="$(git rev-parse HEAD)"
FORGE_COMMIT="$(git rev-parse HEAD:forge)"
GODOT_VERSIONE="$("$GODOT" --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.stable.*/\1-stable/')"
DATA="$(date +%d/%m/%Y)"
GIORNI="${FRG_GIORNI:-7}"
FILE_MASSIMI=1600
[[ "$GIORNI" =~ ^[1-9][0-9]?$ ]] && [ "$GIORNI" -le 60 ] \
  || { echo "FRG_GIORNI deve essere un numero da 1 a 60, non «$GIORNI»"; exit 1; }
# Scade alla fine del giorno, ora italiana
SCADE="$(TZ=Europe/Rome date -d "$(TZ=Europe/Rome date -d "+$GIORNI days" +%F) 23:59:59" +%s)"
SCADE_DATA="$(TZ=Europe/Rome date -d "@$SCADE" +%d/%m/%Y)"

echo "== Pacchetto $NOME (commit ${COMMIT:0:7}, Forge ${FORGE_COMMIT:0:7}, Godot $GODOT_VERSIONE), funziona fino al $SCADE_DATA"
rm -rf "$P"
mkdir -p "$P/registri" "$P/gioco/ponte" "$P/gioco/forge/forge-gui" "$P/gioco/LICENZE"

echo "== 1. Ponte e librerie"
# Maven Central a volte rifiuta le macchine di GitHub per qualche minuto (errore 429): si riprova, aspettando di più ogni
# volta. -U perché Maven ricorda i rifiuti e senza non chiederebbe di nuovo
compila() {
  (cd bridge && "$MVN" -B -q "$@" -DskipTests package dependency:copy-dependencies \
    -DincludeScope=runtime -DoutputDirectory=target/librerie)
}
compila || { sleep 30; compila -U; } || { sleep 90; compila -U; } || { sleep 240; compila -U; }
cp "bridge/target/frg-bridge-$VERSIONE.jar" "$P/gioco/ponte/"
cp bridge/target/librerie/*.jar "$P/gioco/ponte/"
cp "$QUI/ponte.cfg" VERSION "$P/gioco/"

echo "== 2. Dati di Forge"
python3 "$QUI/dati_forge.py" forge/forge-gui/res "$P/gioco/forge/forge-gui/res"

echo "== 3. Client esportato per Windows"
# Godot vuole il modello in client/export_presets.cfg, nome che .gitignore esclude ovunque: sta qui con un altro nome.
# Si esporta solo il pacchetto dei dati, GIOCA.pck (non serve il modello di esportazione, che non è firmato):
# l'eseguibile è il Godot ufficiale firmato, che all'avvio apre da solo il .pck con il suo stesso nome accanto a sé.
cp "$QUI/modello-windows.cfg" client/export_presets.cfg
printf '[pacchetto]\nscade=%s\n' "$SCADE" > client/scadenza.cfg
trap 'rm -f "$RADICE/client/export_presets.cfg" "$RADICE/client/scadenza.cfg"' EXIT
"$GODOT" --headless --path client --import > "$USCITA/godot-import.log" 2>&1 || true
"$GODOT" --headless --path client --export-pack "Windows" "$P/GIOCA.pck" 2>&1 | tee "$USCITA/godot-esporta.log"
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" "$USCITA/godot-import.log" "$USCITA/godot-esporta.log"; then
  echo "Errori di Godot nell'importazione o nell'esportazione"; exit 1
fi
test -s "$P/GIOCA.pck"
grep -aq "scade=$SCADE" "$P/GIOCA.pck" || { echo "La scadenza non è dentro GIOCA.pck: lo zip non scadrebbe mai"; exit 1; }
test "$(basename "$GODOT_WINDOWS")" = "Godot_v${GODOT_VERSIONE}_win64.exe" \
  || { echo "GODOT_WINDOWS non è Godot $GODOT_VERSIONE per Windows: $GODOT_WINDOWS"; exit 1; }
cp "$GODOT_WINDOWS" "$P/GIOCA.exe"

echo "== 4. File per chi prova e licenze"
# Testi per il Blocco note di Windows: a capo CRLF e firma UTF-8, così gli accenti si leggono su ogni versione
per_windows() {
  sed -e "s|@VERSIONE@|$VERSIONE|g" -e "s|@GODOT@|$GODOT_VERSIONE|g" -e "s|@COMMIT@|$COMMIT|g" -e "s|@FORGE_COMMIT@|$FORGE_COMMIT|g" -e "s|@DATA@|$DATA|g" -e "s|@SCADENZA@|$SCADE_DATA|g" "$1" \
    | sed 's/$/\r/' | { printf '\xef\xbb\xbf'; cat; } > "$2"
}
per_windows "$QUI/LEGGIMI.txt" "$P/LEGGIMI.txt"
per_windows "$QUI/IDEE.txt" "$P/IDEE.txt"
L="$P/gioco/LICENZE"
per_windows "$QUI/LICENZE.txt" "$L/LICENZE.txt"
cp COPYING "$L/GPL-3.0.txt"
cp client/LICENZA.md "$L/GIOCA-LICENZA.md"
cp forge/LICENSE "$L/Forge-LICENSE.txt"
cp client/caratteri/OFL-Alegreya.txt client/caratteri/OFL-AlegreyaSans.txt "$L/"
cp client/caratteri/FONTI.md "$L/caratteri-FONTI.md"
cp client/suoni/FONTI.md "$L/suoni-FONTI.md"
for f in LICENSE.txt COPYRIGHT.txt; do
  curl -sSfL --retry 4 -o "$L/Godot-$f" "https://raw.githubusercontent.com/godotengine/godot/$GODOT_VERSIONE/$f"
done
python3 "$QUI/licenze.py" "$P/gioco/ponte" "$L"

echo "== 5. Java ridotto per Windows"
"$QUI/runtime.sh" "$P" "${JDK_CACHE:-$HOME/.cache/frg-temurin}"

echo "== 6. Zip"
# «Estrai tutto…» di Windows rallenta con il numero dei file: se tornano a crescere (per esempio aggiornando Forge)
# meglio accorgersene qui che dal PC di chi prova. Vedi strumenti/pacchetto/dati_forge.py
FILE="$(find "$P" -type f | wc -l)"
[ "$FILE" -le "$FILE_MASSIMI" ] || { echo "Troppi file nel pacchetto: $FILE, massimo $FILE_MASSIMI"; exit 1; }
du -sh "$P/GIOCA.exe" "$P/GIOCA.pck" "$P/gioco/runtime" "$P/gioco/ponte" "$P/gioco/forge" "$P"
python3 "$QUI/comprimi.py" "$P" "$(dirname "$P")/$NOME-windows.zip"
echo "== Fatto: $(dirname "$P")/$NOME-windows.zip"
