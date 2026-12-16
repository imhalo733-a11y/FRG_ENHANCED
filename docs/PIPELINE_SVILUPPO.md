# Pipeline di sviluppo — FRG_ENHANCED

> Riferimento operativo della pipeline autonoma con Claude, in vigore dal 29/11/2026. Ricalca quella di Cardalyst, adattata a un progetto che dipende da Forge.

## Ruoli

- **Responsabile del progetto:** indica le direzioni (Issue o obiettivi), approva i mockup delle schermate, fa le prove grafiche sul suo PC Windows e decide le azioni esterne non annullabili.
- **Claude:** esegue l'intero ciclo (analisi, scelte tecniche, modifica, prove, PR, CI, merge con CI verde, resoconto) su un checkout cloud e branch dedicati.
- **GitHub:** `main` è la fonte di verità; le Issues sono l'unico backlog; la CI `Verifica` è il controllo obbligatorio di ogni PR.

## Ciclo di lavoro

1. Leggere `CLAUDE.md`, `EMERGENCY.md`, `AGENTS.md`, `docs/STATO_PROGETTO.md`, `docs/PIANO.md` e la Issue con i commenti.
2. Fissare il piano: obiettivo verificabile, cosa non deve cambiare, come dimostrarlo, condizioni di stop.
3. Branch dedicato dall'ultimo `main`; modifica minima coerente; commit in italiano.
4. Prove locali (sotto), poi PR verso `main` collegata alla Issue.
5. Merge solo secondo la regola sotto; poi resoconto sintetico al responsabile.
6. Problemi indipendenti emersi → Issue separate, senza allargare la PR.

## Regola di merge con CI verde

Il repository privato sul piano GitHub gratuito non permette protezioni del branch che impongano i controlli: la regola è di processo, e il rischio residuo è accettato consapevolmente.

Il merge autonomo è consentito solo quando **tutte** le condizioni sono vere:

- la PR riguarda una Issue o un obiettivo indicato dal responsabile e le scelte sono documentate nella PR;
- il check `Verifica` ha esito `success` **sullo SHA esatto della testa della PR** e nessun altro check è fallito, annullato o in corso, salvo `Foto (non bloccante)`, che serve solo alla revisione grafica e non si aspetta;
- nessun conflitto e branch aggiornata rispetto a `main`;
- diff controllato: niente modifiche dentro `forge/` (salvo lo spostamento del commit nelle PR di aggiornamento), niente segreti, niente modifiche estranee allo scope.

Con CI rossa, assente o non leggibile **non si esegue mai il merge**. Un nuovo avvio del job è ammesso una sola volta e solo per confermare un fallimento estraneo alla PR, documentato con un commento. Merge con metodo `squash`, titolo in italiano.

## Regole GitHub

- **Branch**: `tipo/numero-descrizione-breve`, con tipo `funzione`, `correzione`, `doc` o `manutenzione` e il numero della Issue quando c'è (per esempio `funzione/2-ponte-sola-lettura`). I branch si cancellano dopo il merge.
- **Commit e titoli delle PR**: `tipo: cosa cambia`, al presente; tipi `funzione`, `correzione`, `doc`, `test`, `stile`, `rifattorizzazione`, `manutenzione`. La versione tra parentesi alla fine quando la PR la cambia.
- **Issue e PR**: si usano i modelli in `.github/` e le etichette standard (`bug`, `funzione`, `bloccante`, `priorità-alta`, `priorità-bassa`, `documentazione`, `in-attesa`, `scartata`), più `fase-N` per indicare la fase del piano. Le idee scartate si chiudono con `scartata` e il motivo.
- **Licenza**: GPL-3.0, la stessa di Forge.

## Versioni

`VERSION` resta `0.0.0` finché non esiste qualcosa da eseguire. Dalla prima PR che produce un ponte o un client funzionante: `0.1.0-alpha.1`, poi l'alpha successiva per ogni PR che cambia comportamento o aspetto, la minor per un salto di fase. Le PR solo di documentazione, test o processo non cambiano versione. Ogni cambio di versione aggiunge la voce in cima a `CHANGELOG.md` e aggiorna `docs/STATO_PROGETTO.md`.

## Forge come submodule

- `forge/` punta a un commit preciso di `Card-Forge/forge` (`shallow = true`). Inizializzazione: `git submodule update --init --depth 1`.
- Compilazione dei moduli usati dal ponte, da dentro `forge/`:
  ```bash
  mvn -B -pl forge-gui -am flatten:flatten install -DskipTests
  ```
  Costruisce `forge-core`, `forge-game`, `forge-ai`, `forge-gui` nel repository Maven locale (circa 2 minuti nel cloud). `flatten:flatten` scrive pom con la versione già risolta: senza, il ponte non trova le dipendenze (rischio R5). La build completa di Forge, installer compreso, non serve al progetto.
- Ponte: `cd bridge && mvn -B verify` (compila e gioca la partita di prova, circa 70 secondi).
- **Aggiornamento**: PR `manutenzione: aggiorna Forge a <sha breve>` che sposta soltanto il commit del submodule (`git -C forge fetch --depth 1 origin master && git -C forge checkout FETCH_HEAD`), con CI verde. Se il ponte non compila più, si adatta il ponte nella stessa PR o in una successiva; mai Forge.

## CI `Verifica`

Workflow `.github/workflows/verifica.yml`, su Linux. Il job `Verifica` parte a ogni PR, a ogni push su `main` e ad avvio manuale, ma fa cose diverse per non sprecare minuti:

- **PR che toccano codice, protocollo, CI o Forge** (prova completa): checkout con submodule; JDK 17; ripristino della cache Maven, che contiene anche i moduli di Forge già compilati per quel commit del submodule (la compilazione di Forge si rifà solo se il commit cambia); compilazione del ponte e partita IA contro IA (`PonteTest`); Godot (anche lui in cache); controllo degli script del client; partita spettatore; partita Umano contro IA col pilota automatico; partita Commander; partita Commander a 4 col pilota; di nuovo il controllo che `forge/` non abbia modifiche. La lunga partita a 4 IA (spettatore con client di prova in Java) prova solo il ponte: gira solo se la PR cambia qualcosa oltre a `client/` e ai documenti.
- **PR che toccano solo** `docs/`, file `.md`, `LICENSE`, `COPYING`, file `.bat` (che la CI non può provare) o i modelli di Issue e PR: il job controlla `forge/` e finisce verde in pochi secondi. Vale comunque come `Verifica` verde per la regola di merge.
- **Push su `main`**: nessuna prova (le ha già fatte la PR); il job prepara solo le cache (Forge compilato, dipendenze Maven, Godot), perché le cache create su una branch di PR non sono visibili alle altre PR, quelle di `main` sì.
- **Avvio manuale** (`workflow_dispatch`): prova completa, partita a 4 IA compresa.

Le **foto del tavolo** sono in un workflow separato, `.github/workflows/foto.yml` (check `Foto (non bloccante)`): partono in parallelo alla `Verifica` quando la PR cambia `client/`, oppure ad avvio manuale, e finiscono nel registro come testo (`FOTO-RIGA`). Non bloccano il merge: prima, dentro la `Verifica`, costavano da 6 a 15 minuti a ogni PR del client.

Le esecuzioni di una PR superate da un nuovo push sulla stessa PR vengono annullate; su `main` no, per non interrompere il salvataggio delle cache.
