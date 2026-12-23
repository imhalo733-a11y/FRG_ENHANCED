# Pipeline di sviluppo — FRG_ENHANCED

> Riferimento operativo della pipeline autonoma con Claude, in vigore dal 29/11/2026. Ricalca quella di Cardalyst, adattata a un progetto che dipende da Forge.

## Ruoli

- **Responsabile del progetto:** indica le direzioni (Issue o obiettivi), approva i mockup delle schermate, fa le prove grafiche sul suo PC Windows e decide le azioni esterne non annullabili.
- **Claude:** esegue l'intero ciclo (analisi, scelte tecniche, modifica, prove, PR, CI, merge con CI verde, resoconto) su un checkout cloud e branch dedicati.
- **GitHub:** `main` è la fonte di verità; le Issues sono l'unico backlog; la CI `Verifica` è il controllo obbligatorio di ogni PR.

## Ciclo di lavoro

1. Partire da `CLAUDE.md` e aprire solo i documenti che il lavoro tocca; leggere la Issue con i commenti, se c'è.
2. Fissare il piano: obiettivo verificabile, cosa non deve cambiare, come dimostrarlo, condizioni di stop.
3. Branch dedicato dall'ultimo `main`; modifica minima coerente; commit in italiano.
4. Prove locali (sotto), poi PR verso `main`.
5. Merge secondo la regola sotto; poi resoconto sintetico al responsabile.
6. Problemi indipendenti emersi → Issue separate, senza allargare la PR.
7. A PR unita il thread si chiude. Il blocco successivo parte in un thread nuovo.

## Regola di merge con CI verde

Il merge è consentito solo quando **tutte** le condizioni sono vere:

- la PR riguarda un obiettivo indicato dal responsabile e le scelte sono documentate nella PR;
- il check `Verifica` ha esito `success` **sullo SHA esatto della testa della PR**; se la PR cambia lo zip, anche i due check `Pacchetto`. `Foto (non bloccante)` serve solo alla revisione grafica e non si aspetta;
- nessun conflitto e branch aggiornata rispetto a `main`;
- diff controllato: niente modifiche dentro `forge/` (salvo lo spostamento del commit nelle PR di aggiornamento), niente segreti, niente modifiche estranee allo scope.

**Unione automatica.** Il repository è pubblico, quindi GitHub può imporre la regola da solo. Dal 23/12/2026 su `main` è attiva la regola «Protezione main», che richiede `Verifica` verde con branch aggiornata: Claude controlla il diff, accende l'unione automatica (metodo `squash`) e chiude il turno: GitHub unisce appena i controlli sono verdi. Se la PR cambia lo zip, l'unione si accende solo dopo i check `Pacchetto` verdi, perché GitHub non li aspetta. Senza quella regola attiva l'unione si fa a mano, alle stesse condizioni.

Con CI rossa, assente o non leggibile **non si esegue mai il merge**. Un nuovo avvio del job è ammesso una sola volta e solo per confermare un fallimento estraneo alla PR, documentato con un commento. Titolo in italiano.

## Regole GitHub

- **Branch**: uno per lavoro, con il nome che assegna l'ambiente di Claude o uno descrittivo. Si cancellano dopo il merge.
- **Commit e titoli delle PR**: `tipo: cosa cambia`, al presente; tipi `funzione`, `correzione`, `doc`, `test`, `stile`, `rifattorizzazione`, `manutenzione`.
- **Issue e PR**: si usano i modelli in `.github/` e le etichette standard (`bug`, `funzione`, `bloccante`, `priorità-alta`, `priorità-bassa`, `documentazione`, `in-attesa`, `scartata`), più `fase-N` per indicare la fase del piano. Per chiudere una Issue insieme alla PR serve la parola inglese: `Closes #N`. Le idee scartate si chiudono con `scartata` e il motivo.
- **Licenze** (`LICENZE.md`): il client è di Daniele Diciolla, tutti i diritti riservati; tutto il resto è GPL-3.0, come Forge.

## Versioni

Una PR che cambia ciò che il giocatore vede o prova aggiunge un file in `novita/` (come: `novita/README.md`) e **non** tocca il numero di versione. Così due lavori paralleli non si scontrano.

La versione cambia solo quando serve uno zip da provare, in una PR apposta: `strumenti/nuova-versione.sh` raccoglie le novità in `CHANGELOG.md` e aggiorna `VERSION` e `bridge/pom.xml`. Si alza l'alpha; la minor a ogni salto di fase. Unita quella PR, la CI `Pacchetto` costruisce lo zip.

## Forge come submodule

- `forge/` punta a un commit preciso di `Card-Forge/forge` (`shallow = true`). Inizializzazione: `git submodule update --init --depth 1`.
- Compilazione dei moduli usati dal ponte, da dentro `forge/`:
  ```bash
  mvn -B -pl forge-gui -am flatten:flatten install -DskipTests
  ```
  Costruisce `forge-core`, `forge-game`, `forge-ai`, `forge-gui` nel repository Maven locale (circa 2 minuti nel cloud). `flatten:flatten` scrive pom con la versione già risolta: senza, il ponte non trova le dipendenze (rischio R5). La build completa di Forge, installer compreso, non serve al progetto.
- **Aggiornamento**: PR `manutenzione: aggiorna Forge a <sha breve>` che sposta soltanto il commit del submodule (`git -C forge fetch --depth 1 origin master && git -C forge checkout FETCH_HEAD`), con CI verde. Se il ponte non compila più, si adatta il ponte nella stessa PR o in una successiva; mai Forge.

## Prove locali, prima di inviare

GitHub Actions è gratuito per i repository pubblici, ma un controllo rosso costa un giro in più a tutti. In locale si prova ciò che la PR può rompere; la CI resta la conferma su una copia pulita.

| Prova | Quando | Quanto dura nel cloud |
| --- | --- | --- |
| `strumenti/controlla-colori.sh` e `strumenti/controlla-misure.sh` | cambia il client | secondi |
| `"$GODOT" --headless --path client --import`, senza righe `SCRIPT ERROR`, `Parse Error` o `ERROR:` | cambia il client | 6 secondi |
| `strumenti/controlla-nomi.sh`, dopo l'importazione: trova un nome che non esiste chiamato da un file all'altro (`tavolo.voli.x`), che l'importazione non vede | cambia il client | 3 secondi |
| `cd bridge && mvn -B verify` | cambia il ponte o il protocollo | 2 minuti |
| `strumenti/prova-partite.sh spettatore umano due commander` | cambia il gioco | 2 minuti e mezzo |
| `strumenti/prova-partite.sh tavolo4` | cambia il tavolo a 3 o 4 giocatori | 7 minuti |

Per le partite servono Forge compilato (sopra), il ponte compilato (`cd bridge && mvn -B -q -DskipTests package`) e `GODOT` con il percorso di Godot 4.7.1. Nell'ambiente cloud «frg_enhanced» è già tutto pronto all'avvio e basta `GODOT=godot`. Se una prova fallisce si rilancia solo quella.

## CI `Verifica`

Workflow `.github/workflows/verifica.yml`, su Linux. Parte a ogni PR, a ogni push su `main` e ad avvio manuale, ma fa cose diverse:

- **PR che toccano codice, protocollo, CI o Forge** (prova completa): checkout con submodule; JDK 17; cache Maven con i moduli di Forge già compilati per quel commit; prove del ponte (`mvn verify`); Godot in cache; controllo degli script del client; scadenza del pacchetto; poi **tutte le partite di prova insieme** con `strumenti/prova-partite.sh`, lo stesso comando che si usa in locale. La partita a 4 fra sole IA (8-28 minuti) prova solo il ponte: gira solo se cambiano ponte, protocollo, Forge o la prova stessa. Il numero di versione da solo non la fa partire.
- **PR che toccano solo** `docs/`, file `.md`, `LICENSE`, `COPYING`, file `.bat` (che la CI non può provare) o i modelli di Issue e PR: il job finisce verde in pochi secondi. Vale comunque come `Verifica` verde.
- **Push su `main`**: nessuna prova (le ha già fatte la PR); prepara solo le cache, perché quelle create su una branch di PR non sono visibili alle altre PR.
- **Avvio manuale**: prova completa, partita a 4 IA compresa.

Le **foto del tavolo** sono in `.github/workflows/foto.yml` (check `Foto (non bloccante)`): partono quando la PR cambia `client/` e finiscono nel registro come testo (`FOTO-RIGA`), perché dal cloud di Claude i file caricati su GitHub non si possono scaricare.

Il **pacchetto** per Windows (`.github/workflows/pacchetto.yml`) si costruisce quando cambia la versione, quando una PR tocca il pacchetto e ad avvio manuale.

Le esecuzioni di una PR superate da un nuovo push vengono annullate; su `main` no, per non interrompere il salvataggio delle cache.
