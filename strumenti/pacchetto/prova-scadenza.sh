#!/usr/bin/env bash
# FRG_ENHANCED — prova della scadenza del pacchetto (client/script/scadenza.gd, docs/PACCHETTO.md). GPL-3.0.
#
# Apre il client come se fosse il pacchetto, in una cartella vuota, con un finto sito che dice la data che vogliamo.
# Se la copia è valida il gioco va avanti e si ferma dopo, perché manca la cartella «gioco»; se è scaduta lo dice.
# Il finto sito ha un certificato che nessuno riconosce, come sembrano tutti quando l'orologio del PC è sbagliato.
# «Orologio del PC avanti» = per il PC lo zip è scaduto ieri, per il sito siamo a tre giorni fa.
# Uso: GODOT=/percorso/godot strumenti/pacchetto/prova-scadenza.sh   (dopo «godot --import»)
set -euo pipefail
: "${GODOT:?Imposta GODOT con il percorso di Godot per Linux}"
RADICE="$(cd "$(dirname "$0")/../.." && pwd)"
T="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$T"' EXIT
mkdir "$T/vuota"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=prova -keyout "$T/chiave.pem" -out "$T/cert.pem" 2>/dev/null

# /<spostamento in secondi> risponde 404 con la data di adesso spostata; /muto non risponde mai
cat > "$T/sito.py" <<'PY'
import http.server, ssl, sys, time
from email.utils import formatdate
class Sito(http.server.BaseHTTPRequestHandler):
    def do_HEAD(self):
        if self.path == "/muto":
            time.sleep(60)
        self.send_response_only(404)
        self.send_header("Date", formatdate(time.time() + int(self.path[1:]), usegmt=True))
        self.end_headers()
    def log_message(self, *a): pass
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Sito)
c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
c.load_cert_chain(sys.argv[1] + "/cert.pem", sys.argv[1] + "/chiave.pem")
s.socket = c.wrap_socket(s.socket, server_side=True)
open(sys.argv[1] + "/porta", "w").write(str(s.server_address[1]))
s.serve_forever()
PY
python3 "$T/sito.py" "$T" &
for _ in $(seq 50); do [ -s "$T/porta" ] && break; sleep 0.1; done
SITO="https://127.0.0.1:$(cat "$T/porta")"
GIORNO=86400
VALIDA="Manca la cartella"
SCADUTA="Questa versione è scaduta"
SENZA_RETE="collegati a internet"
errori=0

# prova NOME SCADENZA(giorni da adesso) INDIRIZZO FONTE ATTESO [NON_ATTESO]
prova() {
  local codice=0 fine=$(( $(date +%s) + $2 * GIORNO ))
  timeout 60 "$GODOT" --headless --path "$RADICE/client" -- --prova "--pacchetto=$T/vuota" \
    "--prova-scadenza=$fine" "--prova-data=$3" > "$T/esce.txt" 2>&1 || codice=$?
  if [ "$codice" = 3 ] && grep -q "($4)" "$T/esce.txt" && grep -q "$5" "$T/esce.txt" \
      && ! { [ -n "${6:-}" ] && grep -q "$6" "$T/esce.txt"; } && ! grep -E "SCRIPT ERROR|Parse Error" "$T/esce.txt"; then
    echo "scadenza: $1 OK"
  else
    echo "scadenza: $1 FALLITA (codice $codice)"; cat "$T/esce.txt"; errori=1
  fi
}

prova "zip valido" 3 "$SITO/0" "da internet" "$VALIDA" "$SCADUTA"
prova "zip scaduto" -1 "$SITO/0" "da internet" "$SCADUTA" "$SENZA_RETE"
prova "orologio del PC avanti, zip valido" -1 "$SITO/-$((3 * GIORNO))" "da internet" "$VALIDA" "$SCADUTA"
prova "orologio del PC indietro, zip scaduto" 1 "$SITO/$((3 * GIORNO))" "da internet" "$SCADUTA" "$SENZA_RETE"
prova "senza internet, zip valido" 3 "https://127.0.0.1:1/" "dal PC" "$VALIDA" "$SCADUTA"
prova "senza internet, zip scaduto" -1 "https://127.0.0.1:1/" "dal PC" "$SENZA_RETE"
prova "sito che non risponde, zip valido" 3 "$SITO/muto" "dal PC" "$VALIDA" "$SCADUTA"
prova "sito con l'orologio azzerato, zip valido" 3 "$SITO/-$((20000 * GIORNO))" "dal PC" "$VALIDA" "$SCADUTA"
exit "$errori"
