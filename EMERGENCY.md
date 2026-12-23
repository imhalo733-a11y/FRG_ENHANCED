# EMERGENCY — FRG_ENHANCED

> Punto unico di ripartenza del progetto se vengono perse chat, memoria o contesto operativo.
>
> **Fonte di verità:** repository GitHub `imhalo733-a11y/FRG_ENHANCED`, branch `main`.
> Questo file non sostituisce i documenti tecnici: contiene ciò che serve per ricostruire il metodo di lavoro senza fare danni.

## 1. Se stai leggendo questo in una nuova chat

1. Considera il repository GitHub e il suo `main` la fonte persistente di verità. Non ricostruire decisioni da ricordi o supposizioni.
2. Leggi `CLAUDE.md` e `docs/STATO_PROGETTO.md`; poi `docs/PIANO.md` e `AGENTS.md`, se davvero si è perso tutto.
3. Controlla le **GitHub Issues aperte** per backlog e priorità.
4. Prima di toccare codice che usa Forge, leggi il codice di Forge in `forge/`: mai inventare nomi di classi o metodi.
5. Non implementare automaticamente una Issue. Lavora su una Issue quando il responsabile la indica.

## 2. Cos'è FRG_ENHANCED

Un client grafico desktop **non ufficiale** per [Forge](https://github.com/Card-Forge/forge), il motore di regole open source per Magic: The Gathering. Forge resta intatto e gioca la partita; un ponte Java traduce le sue richieste in JSON; un client Godot le disegna. Obiettivo: un'interfaccia che un giocatore alle prime armi con Commander capisca senza manuale. Dettagli in `docs/PIANO.md`.

Non è affiliato a Wizards of the Coast né al team di Forge. È gratuito e non commerciale. Licenze (`LICENZE.md`): client Godot di Daniele Diciolla, tutti i diritti riservati; ponte e resto del repository GPL-3.0, come Forge.

## 3. Regole che non si devono perdere

- `main` è la versione ufficiale; si lavora su branch dedicati e si integra con pull request.
- **Il codice in `forge/` non si modifica mai.** È un submodule fissato su un commit di Card-Forge/forge; si aggiorna solo spostando quel commit, con una PR dedicata.
- Il client non conosce le regole di Magic: mostra lo stato e le opzioni che il motore gli manda.
- Si lavora solo a ciò che il responsabile ha avviato (`docs/STATO_PROGETTO.md`). Non si anticipano altre funzioni.
- Nessuna dichiarazione di successo senza una prova reale (compilazione, partita, CI).
- Progetto gratuito: niente vendita, pubblicità, donazioni; niente «Magic», «MTG» o nomi di prodotti Wizards nel nome o nel logo; niente asset copiati da prodotti commerciali.
- Le decisioni importanti finiscono nel repository. Una decisione che vive solo in chat è fragile.
- Prima di qualsiasi cambiamento, valutarne l'impatto strutturale in modo proporzionato. Se richiede di toccare molto più del necessario, fermarsi e preferire la soluzione più conservativa.

## 4. Backlog: GitHub Issues, non una seconda TODO

Le GitHub Issues sono l'unica lista di cose da fare.

- una Issue = un blocco coerente e realmente chiudibile;
- se il lavoro cresce o cambia natura, dividerlo;
- chiudere o aggiornare le Issue quando cambia lo stato reale;
- una Issue aperta non è autorizzazione automatica a implementare.

## 5. Pipeline: responsabile → Claude, in autonomia

Il responsabile dà le direzioni (quale Issue, quale risultato); Claude esegue l'intero ciclo. Dettagli in [`docs/PIPELINE_SVILUPPO.md`](docs/PIPELINE_SVILUPPO.md).

1. Il responsabile indica la Issue o l'obiettivo.
2. Claude ricostruisce lo stato dal repository (sezione 1) e legge la Issue con i commenti.
3. Claude decide le scelte tecniche, le documenta nella PR e le spiega in italiano semplice: il responsabile deve capire **cosa** fa ogni pezzo e **perché**.
4. Branch dedicato dall'ultimo `main`, prove locali, commit in italiano, PR collegata alla Issue se c'è.
5. **Merge autonomo soltanto con CI `Verifica` verde** sullo SHA esatto della PR. Con CI rossa: diagnosi, correzione, nuova CI; mai merge.
6. Restano al responsabile: approvazione dei mockup delle schermate, prove grafiche sul suo PC, e le azioni esterne non annullabili (contatti con il team di Forge o la sua community, pull request verso Forge, cambio di visibilità del repository, distribuzione di build ad altre persone, servizi a pagamento).
7. Dopo il merge Claude invia un resoconto sintetico: esito, PR/SHA, cosa è cambiato, cosa verificare.

## 6. Come pianificare un lavoro

Prima di modificare, chi esegue deve poter rispondere **sì** a tutte e tre:

- so esattamente **cosa deve risultare vero** alla fine?
- so chiaramente **cosa non deve cambiare** (Forge, fasi, design approvato)?
- so **come dimostrare** che il lavoro è corretto (compilazione, partita, CI)?

## 7. Quando aggiornare questo file

Solo se cambia: metodo di lavoro, fonte di verità, un vincolo fondamentale, la procedura di ripartenza. Non usarlo come changelog.
