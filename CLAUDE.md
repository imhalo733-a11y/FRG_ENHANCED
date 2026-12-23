# FRG_ENHANCED — istruzioni per le sessioni Claude

Client Godot non ufficiale per Forge: Forge gioca la partita, il ponte Java (`bridge/`) la traduce in JSON, il client (`client/`) la disegna. Questo file basta per cominciare: il resto si apre **solo se il lavoro lo tocca**, leggendo la sezione che serve (`grep -n '^#' file`).

| Se il lavoro tocca… | Leggi |
| --- | --- |
| Che cosa è in corso adesso | `docs/STATO_PROGETTO.md` (una pagina) |
| Ponte, protocollo, registro della partita | `docs/PONTE.md`, `protocol/README.md`, `docs/IGUIGAME.md` |
| Client | `docs/CLIENT.md`; se si vede, anche `docs/STILE_GRAFICO.md` |
| Zip per Windows | `docs/PACCHETTO.md` |
| CI, PR, versioni, aggiornamento di Forge | `docs/PIPELINE_SVILUPPO.md` |
| Ambito, fasi, decisioni di progetto | `docs/PIANO.md` |
| Regole di codice e licenze, se non le conosci già | `AGENTS.md` |
| Si è perso il contesto del progetto | `EMERGENCY.md` |

Se c'è una Issue indicata, leggila con i commenti. Submodule vuoto: `git submodule update --init --depth 1`.

## Regole che non si negoziano
- **Mai modificare `forge/`.** Si aggiorna solo il commit del submodule, con una PR dedicata. Mai inventare nomi di classi o metodi di Forge: si cercano nel codice.
- **Merge solo con CI `Verifica` verde sullo SHA esatto della PR.** CI rossa: diagnosi e correzione, mai merge. Mai commit diretti su `main`.
- Mai saltare, disattivare o indebolire un test o un controllo per ottenere il verde. Mai indebolire il filtro delle informazioni nascoste.
- Commit e PR in italiano, `tipo: cosa cambia`, al presente.
- Si lavora solo a ciò che il responsabile ha avviato: è scritto in `docs/STATO_PROGETTO.md` o lo dice lui.
- Ogni schermata nuova o cambio di design visibile parte da un mockup approvato.
- Chiedi prima soltanto: mockup e scelte di design visibili, contatti con il team o la community di Forge, PR verso Forge, cambio di visibilità del repository, distribuzione di build ad altre persone, servizi a pagamento.

## Come si lavora senza sprechi
- **Un thread, un blocco.** A PR unita il thread si chiude dopo aver salvato ciò che serve al prossimo; il blocco dopo parte in un thread nuovo. Le conversazioni lunghe sono la spesa più grande.
- **Prima di inviare**, le prove in locale (`docs/PIPELINE_SVILUPPO.md`): un controllo rosso su GitHub costa più della prova fatta prima.
- **Le novità si scrivono una volta sola**, in un file di `novita/`. `VERSION`, `CHANGELOG.md` e `bridge/pom.xml` si toccano solo quando si fa uno zip.
- Al massimo due lavori di codice insieme, su parti diverse del gioco.

## Con il responsabile
Spiega in italiano semplice cosa hai fatto e perché: non scrive Java né GDScript, ma deve capire ogni pezzo. Sii critico anche con le sue idee. Dopo ogni merge un resoconto breve: esito, PR, cosa è cambiato, cosa verificare.
