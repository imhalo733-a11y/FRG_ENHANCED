# Istruzioni per chi sviluppa FRG_ENHANCED

Valgono per qualunque assistente IA (Claude, Codex o altri) e per le persone.

## Regole generali
- `CLAUDE.md` dice da dove cominciare e quale documento aprire per ogni tipo di lavoro. Si legge ciò che il lavoro tocca, non tutto; poi la GitHub Issue pertinente con i commenti.
- La documentazione nel repository è la fonte di verità; non sostituirla con assunzioni tratte da chat precedenti.
- Tutto ciò che è leggibile da persone è in italiano: documentazione, commit, PR, Issue, commenti importanti, testi dell'interfaccia. Gli identificatori nel codice possono restare in inglese, come in Forge.
- Se una richiesta contraddice `docs/PIANO.md`, segnalare la contraddizione e chiedere prima di procedere.
- Essere critici: se un'idea è debole o rischiosa, dirlo con le ragioni, anche se l'ha proposta il responsabile.

## Forge
- **Mai modificare file dentro `forge/`.** Se una soluzione lo richiede, fermarsi e proporre alternative nel ponte o nel client. Una modifica davvero necessaria a Forge si propone al progetto originale, previa decisione del responsabile.
- Prima di scrivere codice che usa Forge, leggere il sorgente in `forge/` e citare file e classi usati. Mai inventare nomi di classi o metodi.
- Compilare i moduli di Forge necessari al ponte da `forge/`: `mvn -B -pl forge-gui -am flatten:flatten install -DskipTests` (Forge richiede JDK 17 o superiore e Maven 3.8.1+). Senza `flatten:flatten` il ponte non risolve le dipendenze di Forge.
- Aggiornare Forge = spostare il commit del submodule in una PR dedicata (`manutenzione: aggiorna Forge a <sha breve>`), con CI verde. Se il ponte non compila più, si adatta il ponte, mai Forge.

## Fasi
- Lavorare solo a ciò che il responsabile ha avviato, scritto in `docs/STATO_PROGETTO.md`. Due fasi possono andare in parallelo se lo decide lui; non si anticipano altre funzioni, anche se sembrano facili.
- Ogni fase ha un criterio di riuscita in `docs/PIANO.md`: dimostrarlo con una prova reale prima di dichiararla chiusa.

## Ponte (`bridge/`)
- Implementa `IGuiGame` e traduce in JSON; non contiene regole di gioco.
- Il protocollo JSON si cambia in un solo posto (`protocol/`), poi si adeguano ponte e client nello stesso commit.
- Le prove automatiche usano partite IA contro IA con mazzi e semi fissati, così sono ripetibili. Ponte e test: `cd bridge && mvn -B verify`. Spiegazione del codice: `docs/PONTE.md`.
- Il filtro delle informazioni nascoste (`FiltroVisibilita`) non si indebolisce mai: il test che verifica l'assenza di fughe è un requisito, non un controllo facoltativo.

## Client (`client/`)
- Non conosce le regole: mostra solo lo stato e le opzioni valide ricevute dal ponte.
- Ogni schermata nuova parte da un mockup in `docs/` approvato dal responsabile.
- Seguire i principi di design di `docs/PIANO.md`, sezione 7.
- I colori si scrivono solo in `client/script/stile.gd` (interfaccia) e `client/script/mana.gd` (mana); negli altri script si usa `Stile.NOME`. La CI lo controlla con `strumenti/controlla-colori.sh`.
- Le regole complete dello stile (token, stati, caratteri, movimento) sono in `docs/STILE_GRAFICO.md`.

## Legale
- Due licenze (`LICENZE.md`): `client/` è di Daniele Diciolla, tutti i diritti riservati (`client/LICENZA.md`); tutto il resto è GPL-3.0 (`COPYING`), come Forge. Un file nuovo prende la licenza della cartella in cui sta. Mai spostare nel client codice che deriva da Forge o dal ponte.
- Nessuna immagine di carte, logo o asset di Wizards of the Coast o di prodotti commerciali nel repository.
- Nessun segreto, token o dato personale nel repository o nei log.

## Tracciabilità
- Commit piccoli e leggibili; un obiettivo coerente per PR; problemi indipendenti diventano Issue separate.
- Le decisioni che devono sopravvivere alle chat vanno in `docs/PIANO.md`; che cosa è in corso in `docs/STATO_PROGETTO.md`; le novità per chi gioca in `novita/`. Ogni fatto si scrive in un posto solo.
- Il repository deve permettere di ricostruire **cosa è cambiato, quando, perché e con quale risultato**.
