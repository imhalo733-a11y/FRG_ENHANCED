#!/usr/bin/env bash
# FRG_ENHANCED — le partite di prova, tutte insieme (GPL-3.0).
#
# La stessa prova in due posti: la CI «Verifica» e il computer di chi sviluppa, prima di inviare una PR.
# Ogni partita ha la sua porta, la sua cartella personale (i mazzi salvati non si mescolano), i suoi registri e i
# suoi log. Dura quanto la partita più lunga, non quanto la somma.
#
# Uso, dalla radice del repository, con Forge e il ponte già compilati e il client già importato:
#   GODOT=/percorso/godot strumenti/prova-partite.sh                    tutte le partite del client
#   GODOT=/percorso/godot strumenti/prova-partite.sh umano commander    solo quelle scritte
# Partite: spettatore umano due online commander tavolo4 quattro-ia
#   quattro-ia prova soltanto il ponte ed è la più lunga (8-28 minuti): parte solo se la si scrive.
# I log restano in PROVE (se non è impostata: /tmp/frg-partite).
set -euo pipefail

RADICE="$(cd "$(dirname "$0")/.." && pwd)"
PROVE="${PROVE:-/tmp/frg-partite}"
M2="${M2:-$HOME/.m2/repository}"
PARTITE=("$@")
[ ${#PARTITE[@]} -gt 0 ] || PARTITE=(spettatore umano due online commander tavolo4)

# ponte PARTITA PORTA ARGOMENTI...: avvia il ponte in sottofondo, con cartella personale e registri solo suoi
ponte() {
  local d="$PROVE/$1" porta="$2"
  shift 2
  (cd "$RADICE/bridge" && exec mvn -B -q -Dmaven.repo.local="$M2" -Duser.home="$d/casa" -Dfrg.registri="$d/registri" \
    exec:java -Dexec.args="--seme 7 --porta $porta --attesa-client 300 $*") > "$d/ponte.log" 2>&1 &
}

# client PARTITA PORTA SECONDI ARGOMENTI...: gioca fino alla fine o fino al tempo massimo
client() {
  local d="$PROVE/$1" porta="$2" secondi="$3"
  shift 3
  HOME="$d/casa" timeout "$secondi" "$GODOT" --headless --path "$RADICE/client" -- --prova \
    "--indirizzo=ws://127.0.0.1:$porta" "$@" > "$d/client.log" 2>&1 || true
}

# c_e FILE TESTO: la riga deve esserci
c_e() {
  grep -q -- "$2" "$1" || { echo "MANCA in $(basename "$1"): $2"; return 1; }
}

# finita PARTITA [LOG]: il client ha finito bene, senza errori di script e senza informazioni nascoste
finita() {
  local f="$PROVE/$1/${2:-client.log}"
  c_e "$f" "PROVA CLIENT OK" || return 1
  if grep -E "SCRIPT ERROR|Parse Error|Informazione nascosta" "$f"; then return 1; fi
}

# tavolo_3d PARTITA: clic, nitidezza e ingrandimento del tavolo 3D (Issue #114)
tavolo_3d() {
  local f="$PROVE/$1/client.log"
  c_e "$f" "tavolo 3D: prospettiva della telecamera uguale al calcolo dei clic" &&
  c_e "$f" "tavolo 3D: lettere del piano disegnate alla taglia vera" &&
  c_e "$f" "tavolo 3D: il mouse sopra la carta .* del piano ne apre l'ingrandimento"
}

# --- Le partite: ognuna finisce con 0 solo se tutti i controlli passano

# Fase 3: IA contro IA seguita da spettatore, animazioni spente
gioca_spettatore() {
  ponte spettatore 8765 --spettatore --veloce
  client spettatore 8765 900 --animazioni=spente
  finita spettatore
}

# Fase 4: Umano contro IA col pilota automatico, animazioni normali.
# Senza mazzi il ponte apre la schermata «Nuova partita»: il pilota sceglie i mazzi semplici
gioca_umano() {
  ponte umano 8766 --durata-max 900
  client umano 8766 900 --prova-mazzi=semplici
  c_e "$PROVE/umano/ponte.log" "Nuova partita: mazzi semplici" &&
  c_e "$PROVE/umano/ponte.log" "Si paga da sola" &&
  c_e "$PROVE/umano/client.log" "mano: carta .* giocata trascinandola con il mouse vero" &&
  c_e "$PROVE/umano/client.log" "mano: carta .* giocata con un clic con il mouse vero" &&
  c_e "$PROVE/umano/client.log" "tavolo dipinto: immagini a posto, pietra e legno si scambiano dalle Opzioni" && finita umano
}

# Fase 9: due persone nella stessa partita, un client per ognuna (client.log e client-2.log)
gioca_due() {
  local d="$PROVE/due"
  ponte due 8771 --umani 2 --durata-max 600
  HOME="$d/casa-2" timeout 600 "$GODOT" --headless --path "$RADICE/client" -- --prova --animazioni=spente \
    --indirizzo=ws://127.0.0.1:8771 > "$d/client-2.log" 2>&1 &
  local secondo=$!
  client due 8771 600 --animazioni=spente
  wait "$secondo" || true
  c_e "$d/ponte.log" "2 persone e 0 IA" && finita due && finita due client-2.log
}

# Fase 9: come su due PC, ognuno con il suo gioco e il suo ponte. Uno ospita e scrive l'invito in un file, l'altro lo
# legge ed entra: prima con un invito a metà e con la chiave sbagliata, poi con quello giusto. Niente Internet né router.
# Il mazzo dell'amico viaggia dal suo ponte a quello di chi ospita
gioca_online() {
  local d="$PROVE/online"
  mkdir -p "$d/registri-2"
  export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Dfrg.online.indirizzi=127.0.0.1"
  ponte online 8772 --durata-max 900
  (cd "$RADICE/bridge" && exec mvn -B -q -Dmaven.repo.local="$M2" -Duser.home="$d/casa-2" -Dfrg.registri="$d/registri-2" \
    exec:java -Dexec.args="--porta 8773 --attesa-client 300 --durata-max 900") > "$d/ponte-2.log" 2>&1 &
  HOME="$d/casa-2" timeout 900 "$GODOT" --headless --path "$RADICE/client" -- --prova --animazioni=spente \
    --indirizzo=ws://127.0.0.1:8773 "--prova-entra=$d/invito" "--prova-mazzi=Elven Empire [KHC] [2021]" > "$d/client-2.log" 2>&1 &
  local secondo=$!
  client online 8772 900 --animazioni=spente "--prova-ospita=$d/invito" "--prova-mazzi=Arm for Battle [CMR] [2020]"
  wait "$secondo" || true
  c_e "$d/ponte.log" "2 persone e 0 IA" && c_e "$d/ponte.log" "Tavolo online chiuso" &&
  finita online && finita online client-2.log || return 1
  # L'invito apre il tavolo a chiunque lo legga: non deve finire in nessun registro
  if grep -rqF -- "$(cat "$d/invito")" "$d"/*.log "$d/registri" "$d/registri-2"; then echo "L'invito è finito in un registro"; return 1; fi
}

# Fase 5: Commander con due mazzi precostruiti di Forge, scelti nella schermata «Nuova partita» come sul PC.
# A partita iniziata la finestra prende la forma del portatile (1366x705): il tavolo si allarga e i clic restano giusti.
# Con --prova-editor (Fase 7) il pilota prima passa da «Mazzi»: copia Arm for Battle, prova ricerca, togli/annulla
# e comandante, la salva come «Prova FRG» e gioca con quella copia
gioca_commander() {
  local p="$PROVE/commander/ponte.log" c="$PROVE/commander/client.log"
  ponte commander 8768 --durata-max 900
  client commander 8768 900 --prova-editor --prova-finestra-dopo=1366x705 "--prova-mazzi=Arm for Battle [CMR] [2020];Arcane Maelstrom [C20] [2020]"
  c_e "$p" "(Commander)" &&
  c_e "$p" "Nuova partita: utente:Prova FRG" &&
  c_e "$c" "prova editor: «Prova FRG» copiato, cambiato, salvato" &&
  c_e "$c" "prova editor: «Prova nuova FRG» fatto con i clic, 100 carte, salvato" &&
  c_e "$c" "prova editor: copia e incolla della lista, comandante per primo" &&
  c_e "$c" "prova editor: versione delle Pianure cambiata in" &&
  c_e "$c" "comandante .* lanciato trascinandolo con il mouse vero" &&
  c_e "$c" "finestra cambiata a partita iniziata: tavolo largo 1743 punti" &&
  tavolo_3d commander && finita commander
}

# Fase 6: Commander a 4, tu contro tre IA, su uno schermo 16:9. Il seme non ripete una partita a 4 (docs/PONTE.md): i turni cambiano.
# Elven Empire: molte creature economiche, così il pilota attacca in ogni partita (con Arm for Battle a volte mai).
# Dalla schermata «Nuova partita»: 3 avversari, IA 1 a caso, IA 2 e IA 3 scelte
gioca_tavolo4() {
  ponte tavolo4 8770 --durata-max 1500
  client tavolo4 8770 1500 --prova-giocatori=4 --prova-finestra=2560x1440 \
    "--prova-mazzi=Elven Empire [KHC] [2021];;Draconic Domination [C17] [2017];Planeswalker Party [CMM] [2023]"
  c_e "$PROVE/tavolo4/ponte.log" "(a caso: IA 1)" && tavolo_3d tavolo4 && finita tavolo4
}

# Fase 6: Commander a 4 IA con un client di prova in Java: prova soltanto il ponte
gioca_quattro-ia() {
  local d="$PROVE/quattro-ia"
  ponte quattro-ia 8769 --spettatore --avversari 3 --veloce --durata-max 1800
  for _ in $(seq 150); do (echo > /dev/tcp/127.0.0.1/8769) 2>/dev/null && break; sleep 2; done
  (cd "$RADICE/bridge" && timeout 1900 mvn -B -q -Dmaven.repo.local="$M2" exec:java \
    -Dexec.mainClass=frg.bridge.ClientProva -Dexec.args="ws://127.0.0.1:8769") > "$d/client.log" 2>&1 ||
    { echo "Il client di prova è finito con un errore"; return 1; }
  c_e "$d/client.log" "giocatori 4" && c_e "$d/client.log" "Informazioni nascoste ricevute: 0"
}

# --- Avvio e resoconto

for p in "${PARTITE[@]}"; do
  declare -F "gioca_$p" > /dev/null || { echo "Partita sconosciuta: $p"; exit 2; }
  [ "$p" = quattro-ia ] || : "${GODOT:?Imposta GODOT con il percorso di Godot per Linux}"
done
# Alla fine, o con Ctrl+C, si chiudono solo i ponti avviati qui
trap 'for p in "${PARTITE[@]}"; do pkill -f -- "-Dfrg.registri=$PROVE/$p/registri(-2)?( |$)" 2>/dev/null || true; done' EXIT

for p in "${PARTITE[@]}"; do
  rm -rf "${PROVE:?}/$p"
  mkdir -p "$PROVE/$p/casa" "$PROVE/$p/casa-2"
  (
    inizio=$SECONDS
    esito=0
    "gioca_$p" > "$PROVE/$p/controlli.log" 2>&1 || esito=1
    echo "$((SECONDS - inizio))" > "$PROVE/$p/secondi"
    echo "$esito" > "$PROVE/$p/esito"
  ) &
done
echo "Partite in corso: ${PARTITE[*]} (log in $PROVE)"
# «wait» senza argomenti: anche i ponti sono figli dei sottoprocessi, quindi qui si aspettano solo le partite
wait

fallite=()
for p in "${PARTITE[@]}"; do
  d="$PROVE/$p"
  # Un file per partita in registri/ (Telemetria del ponte): il confronto tavolo/Forge deve essere avvenuto davvero.
  # Gli avvisi non bloccano. Lo spettatore e le quattro IA non hanno un tavolo da confrontare
  case "$p" in
    spettatore | quattro-ia) ;;
    *) grep -Eqs ' [1-9][0-9]* confronti tavolo/Forge' "$d"/registri/*.txt ||
         { echo "Nel registro non c'è nessun confronto tavolo/Forge" >> "$d/controlli.log"; echo 1 > "$d/esito"; } ;;
  esac
  if [ "$(cat "$d/esito")" = 0 ]; then
    echo "OK       $p, $(cat "$d/secondi") secondi"
  else
    echo "FALLITA  $p, $(cat "$d/secondi") secondi"
    fallite+=("$p")
  fi
done

if [ -n "${GITHUB_ACTIONS:-}" ]; then
  for p in "${PARTITE[@]}"; do
    echo "::group::$p: riepilogo"
    grep "\[ponte\] Mazzi\|\[ponte\] Esito\|Nuova partita" "$PROVE/$p/ponte.log" || true
    grep -v "^\[client\] comando" "$PROVE/$p/client.log" | tail -n 30 || true
    for f in "$PROVE/$p"/registri/*.txt; do [ -f "$f" ] && sed -n 'p;/^Come leggere/q;40q' "$f"; done
    echo "::endgroup::"
  done
fi
for p in "${fallite[@]}"; do
  echo "=== $p: che cosa non va"
  cat "$PROVE/$p/controlli.log"
  echo "=== $p: fine del log del ponte"
  tail -n 60 "$PROVE/$p/ponte.log"
  for f in "$PROVE/$p"/client*.log; do
    echo "=== $p: fine di $(basename "$f")"
    tail -n 60 "$f"
  done
done
[ ${#fallite[@]} -eq 0 ]
