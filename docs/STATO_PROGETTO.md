# Stato del progetto FRG_ENHANCED

Fotografia aggiornata al 13/12/2026. Descrive lo stato corrente; le attività future sono nelle GitHub Issues.

## Riferimenti correnti

- Versione: **0.7.0-alpha.27** (si gioca: Umano contro IA, Commander da 1 a 3 avversari, dal client Godot; il mazzo si sceglie nella schermata «Nuova partita» fra i 184 Commander precostruiti di Forge o i due mazzi semplici).
- **Lavoro corrente: Fase 8 — Veste grafica** (`docs/PIANO.md` sezione 6): stile «Tavolo di casa» su tutto il gioco (Issue #54), pila leggibile, animazioni ed effetti che spiegano cosa succede (Issue #68). La Fase 7 è chiusa (Issue #21 e #22): versioni da 0.6.0-alpha.1 a 0.6.0-alpha.7.
- Forge: submodule `forge/` fissato su `Card-Forge/forge@34fa21c` (30/11/2026, versione 2.0.17-SNAPSHOT).
- Fonte di verità: repository GitHub, branch `main`. Backlog: GitHub Issues.
- Responsabile e titolare: Daniele Diciolla. Licenze (`LICENZE.md`): client Godot tutti i diritti riservati dalla 0.7.0-alpha.25, ponte e resto GPL-3.0.

## Fatto

- 16/12/2026 — Versione 0.7.0-alpha.27: scelta della versione grafica delle carte nell'editor dei mazzi, chiesta dal responsabile (mockup approvato). Clic sulla sigla del set nella lista del mazzo (o nel riquadro del comandante) → finestra con le stampe che Forge conosce, dalla più recente; la versione vale per tutte le copie, si salva nel mazzo di Forge (set e numero da collezione) e in partita la carta ha quell'immagine. «Copia lista» scrive «1 Sol Ring (C21) 263» e «Incolla lista» la rilegge.
- 16/12/2026 — Versione 0.7.0-alpha.26: carte intere di Scryfall (in inglese) nella mano, nello zoom e nell'editor, chieste dal responsabile («come Arena»); sul tavolo resta la cornice con l'illustrazione. Carte dei tuoi mazzi e di quelli delle IA scaricate in sottofondo (75 carte per richiesta a Scryfall), e «Scarica tutte» nelle Impostazioni con il peso stimato (circa 6 GB).
- 16/12/2026 — Versione 0.7.0-alpha.25: paternità del client, chiesta dal responsabile dopo aver reso pubblico il repository. Client Godot di Daniele Diciolla, tutti i diritti riservati; ponte, protocollo e resto GPL-3.0 come Forge (`LICENZE.md`, `client/LICENZA.md`, GPL in `COPYING`). Nel gioco «Client di Daniele Diciolla» nel menu e la finestra «Riconoscimenti» con i crediti dovuti (Forge, Scryfall, Kenney, trame, caratteri, Godot), controllata dalla CI. Il pck del pacchetto resta non cifrato, con il perché in `docs/PACCHETTO.md`.
- 16/12/2026 — Versione 0.7.0-alpha.24 (Issue #97): «Copia lista» e «Incolla lista» nell'editor dei mazzi, chiesti dal responsabile. La lista è testo, una carta per riga; **la prima carta è il comandante** (regola del responsabile, scritta nell'editor e nel `LEGGIMI.txt`), salvo una sezione «Commander» nella lista. La lettura delle righe è quella dell'importazione di Forge; le carte non riconosciute e quelle della riserva si elencano per nome, mai scartate in silenzio.
- 16/12/2026 — Versione 0.7.0-alpha.23: pacchetto «clicchi e giochi» per Windows, chiesto dal responsabile per un amico beta tester (`docs/PACCHETTO.md`). Uno zip da circa 125 MB che si estrae e si gioca senza installare nulla: `GIOCA.exe` (il client esportato) avvia da solo il ponte con il Java ridotto del pacchetto, mostra «Preparo il tavolo…» mentre Forge carica, dice che cosa fare se manca qualcosa e chiude il ponte all'uscita; registri delle partite e console del ponte (`ponte-avvio.log`) in `registri\` accanto al gioco; `LEGGIMI.txt`, `IDEE.txt` da compilare, licenze di ogni parte. Lo costruisce la CI «Pacchetto» e lo prova su una macchina Windows vera (estrazione in una cartella con spazio e accento, due partite col pilota). Sul PC di sviluppo (`GIOCA.bat`) non cambia niente.
- 16/12/2026 — Versione 0.7.0-alpha.22 (Issue #22): l'editor dei mazzi funziona con il mouse. Dalla prova del responsabile in «Nuovo mazzo»: il clic su una carta del catalogo e «tieni premuto per ingrandire» non arrivavano (la carta disegnata si prendeva il mouse), le illustrazioni si chiedevano a Scryfall al limite esatto di 10 al secondo e dopo un «429» restavano grigie per sempre (ora 150 ms fra le richieste, pausa di 30 s dopo un 429 e nuovi tentativi), i pulsanti «+» e «−» della lista erano ovali alti 31 px in righe da 26 e si sovrapponevano, il catalogo mostrava per prime le carte Alchemy «A-» (solo Arena) e le carte Un-set da ridere (ora solo carte stampate su carta, secondo le etichette «Digital» e «Funny» di Forge). Il pilota della CI ora fa un mazzo nuovo solo con clic veri del mouse: Nuovo mazzo, tieni premuto, comandante, terre, «+» e «−», Salva.
- 16/12/2026 — Versione 0.7.0-alpha.21 (Issue #68): correzioni dalla partita a 4 sulla 0.7.0-alpha.20: pulsanti con la scritta dell'azione vera («Non pagare», «Non bloccare», «Annulla il lancio», «Attacca con tutte»…, con il nuovo campo `pagamento` dal ponte), clic su una tua creatura durante l'attacco di un'IA = bloccante preparato, avviso «Adesso non farà nulla» per le abilità con condizioni non soddisfatte (Spinerock Knoll), pila allineata al tuo tappetino.
- 15/12/2026 — Versione 0.7.0-alpha.20 (Issue #68): dalla partita a 4 sulla 0.7.0-alpha.19 («non si capisce mai perché una carta è stata esiliata»), con il mockup approvato dal responsabile: riquadro al centro quando un'IA prende di mira te o una tua carta (carta, bersaglio, com'è finita; il gioco va avanti, si chiude con OK), cronistoria della partita (ultime azioni nella colonna di destra, tutta la partita al clic, con la carta al passaggio del mouse), avviso quando il tuo combattimento salta perché nessuna creatura può attaccare, pila su un tappetino.
- 14/12/2026 — Versione 0.7.0-alpha.19 (Issue #68 e #86): correzioni dalla partita a 4 sulla 0.7.0-alpha.18: massimo di X vero per le magie (parte fissa e mana vincolato esclusi, X impagabile non confermabile), zoom mai sopra le carte dei giocatori, voci interne di Forge fuori dallo zoom, attacco di un'IA spiegato, controllo «terre-oltre-limite» nel registro.
- 13/12/2026 — Versione 0.7.0-alpha.18 (Issue #68 e #86): correzioni dalla partita a 4 sulla 0.7.0-alpha.17: l'ingrandimento non copre i bersagli validi, la scelta di X dice quanto mana puoi pagare e che cosa ottieni, «Auto» spento spiegato, rumore dell'IA di Forge come nota nel registro.
- 13/12/2026 — Versione 0.7.0-alpha.17 (Issue #68): trame vere (CC0, tinte nei colori dello stile) per il legno del tavolo, i tappetini e la carta di segnapunti, «Tocca a te» e nastro.
- 13/12/2026 — Versione 0.7.0-alpha.16: registro della partita in `registri/`, con cronaca di Forge, messaggi, errori e controlli automatici «ATTENZIONE» (danno letale ancora in campo, tavolo diverso da Forge); a fine di ogni partita di prova si legge (regola del responsabile, Issue #86, `docs/PONTE.md`).
- 13/12/2026 — Versione 0.7.0-alpha.15 (Issue #68): correzioni dalla seconda prova a 4: «Annulla» con la priorità non riavvolge più la partita (il «Torna indietro» di Forge è spento), un clic su un altro avversario sposta l'attacco, niente giallo di priorità vecchio sugli avversari, «Annulla» nella scelta dell'abilità, indistruttibile e parole chiave ricevute da altre carte visibili.
- 13/12/2026 — Versione 0.7.0-alpha.14 (Issue #68): correzioni dalla prova a 4 del responsabile: ingrandimento stabile sulle carte tappate, niente carte fantasma «in pagamento» nella pila, pedine uguali sceglibili una per una, fila «Attaccanti» mentre blocchi, regola e segnalini delle radiazioni, danno scritto in parole, +1/+1 e −1/−1 sommati, danni da comandante che non coprono «Comando», copie di Squad illustrate.
- 10/12/2026 — Versione 0.7.0-alpha.13 (Issue #68): tavolo a 4 con tappetini uguali per gli avversari, uno solo per te e un blocco unico ritratto-nome-vita.
- 10/12/2026 — Versione 0.7.0-alpha.12 (Issue #68): terza prova sul tavolo, ingrandimento che resta aperto, attaccanti sul tappetino del padrone, controlli dritti.
- 10/12/2026 — Versione 0.7.0-alpha.11 (Fase 8, Issue #68): segnalini di Monarca ed effetti, avversari da attaccare e danno in arrivo portati nello stile «Tavolo di casa».
- 10/12/2026 — Versione 0.7.0-alpha.10 (Fase 8, Issue #68): la vita cambiata si barra e si riscrive sul segnapunti in 0,4 s.
- 10/12/2026 — Versione 0.7.0-alpha.9 (Fase 8, Issue #68): pila leggibile, cartoncini chiari con testo scuro e taglie più grandi.
- 10/12/2026 — Versione 0.7.0-alpha.8 (Fase 8, Issue #68): menu, «Nuova partita», «I miei mazzi» ed editor su legno, con riquadri a tappetino e azione principale a evidenziatore.
- 10/12/2026 — Versione 0.7.0-alpha.7 (correzioni dalla seconda prova della Fase 7): attacco a più giocatori senza preselezione e con lo spostamento delle creature con un clic sull'altro avversario, istruzioni italiane al posto del testo grezzo di Forge, anteprima del danno distinta dal danno subito, riquadro Comando fisso con Monarca ed effetti come segnalini, ingrandimento stabile, finestra delle modalità su misura, ordine del Monarca leggibile, nomi delle carte sempre in originale (inglese) con il gioco in italiano (deciso con il responsabile).
- 10/12/2026 — Versione 0.7.0-alpha.6 (Fase 8, Issue #68): finestre di scelta nello stile «Tavolo di casa»: tappetino cucito, voce scelta su foglietto cerchiato in rosa, conferma a evidenziatore.
- 10/12/2026 — Versione 0.7.0-alpha.5 (Fase 8, Issue #68): tavolo a 4 nello stile «Tavolo di casa»: tappetini per ogni giocatore, segnapunti a strisce, ordine dei turni evidenziato, fase su nastro.
- 10/12/2026 — Versione 0.7.0-alpha.4 (correzione bloccante dalla seconda prova della Fase 7): nelle partite Commander il comandante morto torna nella zona di comando con la domanda in italiano, e vale di nuovo la regola dei 21 danni da comandante (il ponte non applicava la variante Commander).
- 10/12/2026 — Versione 0.7.0-alpha.3 (Fase 8, Issue #68): tavolo 1 contro 1 nello stile «Tavolo di casa» (schermata pilota): legno, tappetini cuciti, segnapunti a righe, evidenziatore per «puoi agire», cerchio rosa per i bersagli, fase su nastro di carta, richiesta su cartoncino.
- 10/12/2026 — Versione 0.7.0-alpha.2 (correzione dalla prova della Fase 7): la carta grande compare anche durante le scelte sul tavolo (bersagli, carte da scegliere) e nelle finestre che arrivano mentre lanci una carta, non solo con le richieste di un effetto che si risolve.
- 10/12/2026 — Versione 0.7.0-alpha.1 (Fase 8, Issue #68): fondamenta dello stile «Tavolo di casa»: caratteri Source Sans 3 e Kalam (OFL) nel client, tema unico, taglie e raggi in `stile.gd`, controllo CI delle misure scritte a mano (solo in calo).
- 10/12/2026 — **Fase 7 chiusa** (Issue #21 e #22): il responsabile ha provato sul suo PC la 0.6.0-alpha.6: dal menu ha copiato, modificato e salvato un mazzo Commander e ci ha giocato senza aprire Forge; pile e lancio della moneta funzionano. Le correzioni chieste nella stessa prova (carta che chiede accanto alle finestre, ordine delle abilità, attacco e blocco a clic, danno in tempo reale, mana a icone, testi) sono nella 0.6.0-alpha.7, che il responsabile riprova nella prossima partita.
- 10/12/2026 — Versione 0.6.0-alpha.7 (Fase 7, Issue #21 e #22): correzioni dalla prova del responsabile: la carta che chiede grande accanto alle finestre di scelta, ordine delle abilità a righe leggibili, attacco e blocco «prima le creature, poi il bersaglio» con il clic che toglie e rimette, danno sulle creature in tempo reale, mana da dividere con le icone, testi inglesi e «IA 2's» corretti, «Eliminato» al posto della vita negativa.
- 10/12/2026 — Versione 0.6.0-alpha.6 (Fase 7, Issue #54): la finestra del lancio della moneta è grande quanto serve, non più enorme e vuota; i colori del client sono tutti in `stile.gd` e `mana.gd` (passo 1 dello stile, nessun cambio visibile) e la CI lo controlla.
- 09/12/2026 — Versione 0.6.0-alpha.5 (Fase 7, Issue #26): pile di grimorio, cimitero ed esilio con la fila al clic; costi di mana con le nostre icone.
- 09/12/2026 — Versione 0.6.0-alpha.4 (Fase 7, Issue #22): «I miei mazzi» ed editor dei mazzi in Godot, come i mockup approvati; in CI il pilota copia un precostruito, lo cambia, lo salva e ci gioca.
- 09/12/2026 — Versione 0.6.0-alpha.3 (Fase 7, Issue #21): menu iniziale del mockup approvato, «Gioca di nuovo», «Abbandona» e «Torna al menu»; in «Nuova partita» anche i tuoi mazzi.
- 09/12/2026 — Versione 0.6.0-alpha.2 (Fase 7, Issue #21): con «Nuova partita» il ponte gioca più partite con un solo avvio; `abbandona` non resta più bloccato dietro una richiesta. Sul PC non cambia niente finché non arriva il menu.
- 09/12/2026 — Versione 0.6.0-alpha.1 (Fase 7, Issue #22, primo blocco): il ponte elenca, apre, cerca, controlla e salva i mazzi Commander con la logica e la cartella dell'editor di Forge. Nessuna schermata nuova: aspettano il mockup.
- 09/12/2026 — **Fase 6 chiusa** (Issue #40): il responsabile ha giocato sul suo PC una partita Commander a 4 contro tre IA fino alla fine con la 0.5.0-alpha.8 («funziona tutto»). Prossimi passi annotati dal responsabile: la pila più leggibile (carattere e numeri) va nella Fase 7; una cronistoria dei turni o un riassunto di ciò che fanno le IA è una funzione futura, da progettare con un mockup.
- 09/12/2026 — Versione 0.5.0-alpha.9 (Fase 6, Issue #40): i segnalini sulle carte si vedono (oro di Dragon's Hoard, +1/+1, fedeltà…), una pillola per tipo.
- 09/12/2026 — Versione 0.5.0-alpha.8 (Fase 6, Issue #40): la scelta di chi inizia (a più di due giocatori) si fa con pulsanti dentro la finestra di inizio partita, che prima copriva i ritratti e bloccava la partita; il nome del giocatore compare nel messaggio del lancio della moneta.
- 09/12/2026 — Versione 0.5.0-alpha.7 (Fase 6, Issue #40): correzioni dalla prima partita a 4 del responsabile, fermata al turno 41 da Spinerock Knoll (Nascondere): carte da scegliere fuori dal tavolo in una finestra, descrizione in un riquadro senza numeri interni, targa nome e vita, «Giro N», mucchi di pedine uguali, attacco a 4 «prima la creatura, poi l'avversario», finestre «Ho visto» compatte. Manca una partita a 4 completa del responsabile.
- 09/12/2026 — Versione 0.5.0-alpha.6 (Fase 6, Issue #40): Profetizza e Sorveglia chiedono di nuovo al giocatore (il ponte spegne la finestra a trascinamento di Forge, che non gestiva).
- 09/12/2026 — Versione 0.5.0-alpha.5 (Fase 6, Issue #40): la schermata «Nuova partita» sceglie da 1 a 3 avversari, ognuno a caso o scelto; la partita a 4 parte da lì anche nella CI. Fase 6 completa nel codice: manca la prova del responsabile sul PC.
- 09/12/2026 — Versione 0.5.0-alpha.4 (Fase 6, Issue #40): a 4 scegli chi attaccare toccando il ritratto (anello azzurro spesso su chi attacchi adesso) e blocchi solo chi attacca te. Manca «Nuova partita» con il numero di avversari.
- 09/12/2026 — Versione 0.5.0-alpha.3 (Fase 6, Issue #40): il client disegna il tavolo a 4 del mockup approvato (un riquadro per avversario, ordine dei turni, danni da comandante di ciascuno, attaccanti al centro, giocatori eliminati spenti). Nella CI il pilota gioca una partita Commander a 4 fino alla fine. Mancano la scelta dell'avversario da attaccare e «Nuova partita» con il numero di avversari.
- 08/12/2026 — Versione 0.5.0-alpha.2 (Fase 6, Issue #36): le tre scelte che il ponte faceva da solo ora sono del giocatore, con le finestre del mockup approvato (dividere danni o segnalini, scegliere alcune carte in ordine come «Profetizza 2», numeri oltre 9). Nessuna richiesta di Forge resta senza risposta del giocatore, salvo `manipulateCardList`, che il ponte non riceve.
- 08/12/2026 — Versione 0.5.0-alpha.1 (Fase 6, Issue #40): il ponte gioca Commander a 4 (tu contro tre IA, o quattro IA da spettatore); nella CI una partita fra quattro IA arriva alla fine senza informazioni nascoste. Il client disegna ancora un solo avversario.
- 08/12/2026 — Versione 0.4.0-alpha.9: apostrofi dei testi italiani di Forge corretti dal ponte (Issue #38), in attesa della correzione di Forge (PR Card-Forge/forge#11913).
- 08/12/2026 — **Fase 5 chiusa** (Issue #27): il responsabile ha giocato sul suo PC una partita Commander intera, con il mazzo scelto dalla schermata «Nuova partita», fino alla fine, senza aprire Forge. Le tre richieste rare rimaste passano alla Fase 6 (Issue #36).
- 08/12/2026 — Blocco di leggibilità e grafica chiuso (Issue #13): il responsabile ha provato la 0.3.0-alpha.7 («le modifiche funzionano tutte»), anche il blocco con due attaccanti. Pile di grimorio e cimitero e icone di mana nella Issue #26 (Fase 7).
- 08/12/2026 — Versione 0.4.0-alpha.8: correzioni dalla seconda partita Commander del responsabile (seme a caso, «1 carta», forza 0).
- 08/12/2026 — Versione 0.4.0-alpha.7: correzioni dalla prima partita Commander del responsabile.
- 08/12/2026 — Versione 0.4.0-alpha.6: schermata «Nuova partita» con scelta del mazzo (Issue #21, parte 1).
- 08/12/2026 — Versione 0.4.0-alpha.5: ordine delle abilità innescate e mano iniziale al centro.
- 08/12/2026 — Versione 0.4.0-alpha.4: finestre di scelta secondo il mockup approvato.
- 08/12/2026 — Versione 0.4.0-alpha.3: bersagli e scelte sul tavolo secondo il mockup approvato.
- 08/12/2026 — Versione 0.4.0-alpha.2: zona di comando con tassa, danni da comandante e pila leggibile secondo il mockup approvato; corretto il blocco quando Forge chiede di toccare una carta senza OK.
- 08/12/2026 — Fase 5 avviata, versione 0.4.0-alpha.1 (Issue #27): partita Commander con i mazzi precostruiti di Forge dal ponte e nella CI; corretti il blocco all'avvio (carte rivelate dall'IA) e i falsi allarmi del controllo delle informazioni nascoste; il pilota sceglie bersagli e carte.
- 08/12/2026 — Passaggio automatico della priorità, versione 0.3.0-alpha.7 (scelta del responsabile): pulsante Priorità Automatica/Completa; con Automatica Forge passa da solo quando non hai niente da giocare.
- 08/12/2026 — Correzioni dopo la prova di carte illustrate e suoni, versione 0.3.0-alpha.6 (Issue #13): carta nella pila anche pagando a mano, fendente di lama come suono di attacco a ogni attaccante, turno e fase a sinistra e testo della richiesta a destra senza coprire carte, finestra massimizzata. Editor di mazzi: il responsabile conferma il rifacimento in Godot in Fase 7 (Issue #22).
- 07/12/2026 — Carte illustrate e suoni base, versione 0.3.0-alpha.5 (Issue #13): cornice nuova con l'illustrazione di Scryfall e l'illustratore, carta ingrandita con copyright, carte 96×134, sei suoni Kenney CC0 con pulsante Suoni.
- 07/12/2026 — Illustrazioni, prima parte, versione 0.3.0-alpha.4 (Issue #13): indirizzo Scryfall dal ponte solo per le carte visibili, scaricamento con cache nel client. Il disegno delle carte aspetta l'approvazione del mockup «Carte illustrate».
- 07/12/2026 — Correzioni dopo la prima prova, versione 0.3.0-alpha.3 (Issue #13): la carta lanciata resta visibile nella pila mentre paghi, blocco in due clic (tua creatura, poi attaccante) perché Forge preselezionava il primo attaccante, frecce senza scritte né tratteggi.
- 07/12/2026 — Leggibilità del tavolo, versione 0.3.0-alpha.2 (Issue #13): frecce di combattimento, movimenti di gioco (giocare, carta dell'IA mostrata al centro, tappare, pescare, morire, danno), impostazione Animazioni normali/veloci/spente. Manca la prova del responsabile sul suo PC.
- 07/12/2026 — Fase 4 chiusa (Issue #11): il responsabile ha giocato sul suo PC Windows una partita intera contro l'IA, dall'inizio alla fine (sconfitta), solo dal client Godot.
- 06/12/2026 — Fase 4, versione 0.3.0-alpha.1 (Issue #11):
  - protocollo v1 (`protocol/README.md`): prompt, pulsanti, selezione, richieste bloccanti con risposta controllata, comandi del client;
  - ponte: partita Umano contro IA, comandi sul thread dell'interfaccia (R6), richieste bloccanti e divisione del danno (R2, R3), Forge in italiano (R7), stop di fase predefiniti;
  - client: pulsanti, clic, segni sulle carte, riquadri delle richieste; pilota automatico per la CI;
  - CI: partita intera Umano (pilota) contro IA, 17 turni, terre, creature, attacchi e blocchi, nessuna informazione nascosta.

- 30/11/2026 — Fase 3 chiusa (Issue #4): il responsabile ha seguito sul suo PC Windows una partita intera IA contro IA, dall'inizio al vincitore (IA Bianca), guardando solo il client Godot 4.7.1. Avvio con `AVVIA_PONTE.bat` e Maven Wrapper (0.2.0-alpha.2).
- 29/11/2026 — Fase 3, client pronto, versione 0.2.0-alpha.1:
  - client Godot 4.7 in `client/` (`docs/CLIENT.md`) con il layout del mockup approvato;
  - CI: il client segue senza finestre una partita di 68 turni fino al vincitore, senza errori di script, con zone coerenti e nessuna carta coperta con dati; due foto del tavolo scritte nel registro;
  - `AVVIA_PONTE.bat` per Windows.

- 29/11/2026 — Fase 2 chiusa (Issue #3), versione 0.1.0-alpha.1:
  - ponte in `bridge/` (`docs/PONTE.md`): Forge senza finestre, `ProtocolGuiGame` con un `IRemote` JSON, WebSocket su localhost, filtro delle informazioni nascoste;
  - client di prova a riga di comando e test automatico nella CI: partita IA contro IA di 68 turni fino al vincitore, 850 messaggi, nessuna fuga di informazioni, zone coerenti;
  - rischi R1, R4, R5, R6 di `docs/IGUIGAME.md` risolti.
- 29/11/2026 — Fase 1 chiusa (Issue #2):
  - `docs/IGUIGAME.md`: tutti i metodi di `IGuiGame` classificati con riferimento al codice; scoperta di `ProtocolGuiGame`/`IRemote`, che riduce il ponte a un trasporto; 8 rischi (R1-R8), tra cui le informazioni nascoste non filtrate.
  - `protocol/README.md`: bozza v0 del protocollo di stato; `protocol/esempi/`: messaggi reali da una partita di 9 turni registrata con una sonda (576 messaggi, nessun errore).
- 29/11/2026 — Fase 0 chiusa:
  - Forge compilato da sorgente sul PC Windows del responsabile (IntelliJ IDEA, JDK 17 Liberica, Maven incluso): BUILD SUCCESS.
  - Moduli `forge-core`, `forge-game`, `forge-ai`, `forge-gui` compilati nell'ambiente cloud con `mvn -pl forge-gui -am install -DskipTests` (circa 2 minuti).
  - Repository impostato: submodule di Forge, documentazione, modelli di Issue e PR, CI `Verifica`.

## Decisioni operative

- 10/12/2026 — Il responsabile ha deciso l'ordine delle ultime fasi: Fase 8 veste grafica «Tavolo di casa» (Issue #68, piano approvato), Fase 9 online con il pacchetto installabile. La Fase 8 parte dopo la prova e la chiusura della Fase 7.

- 06/12/2026 — Il responsabile ha deciso: **prima tutte le parti difficili, poi la grafica**. Illustrazioni delle carte e rifinitura visiva restano alla Fase 7; nelle Fasi 4-6 l'aspetto delle parti nuove è funzionale, dentro il layout del mockup approvato.

- 06/12/2026 — Dopo la prima partita il responsabile ha deciso di anticipare a prima della Fase 5 le frecce di combattimento e le animazioni di gioco (tappare, giocare una carta, carte giocate dall'IA), con un mockup da approvare (Issue #13). Illustrazioni e audio restano alla Fase 7.

- 07/12/2026 — Il responsabile ha approvato il piano grafico: dopo la leggibilità (Issue #13) e prima della Fase 5 si anticipano le illustrazioni delle carte (da Scryfall, come Forge, solo per le carte visibili) e circa 6 suoni liberi dei gesti. Rifinitura, musica ed eventuali artisti restano alla Fase 7. Dettagli in `docs/PIANO.md`, sezione 3.

- Le decisioni di progetto sono in `docs/PIANO.md`, sezione 3.
- Pipeline e regola di merge: `docs/PIPELINE_SVILUPPO.md`.

## Ambiente del responsabile

- PC Windows con IntelliJ IDEA (versione unificata 2026.3, funzioni gratuite; prova di Ultimate attiva, tornerà alla versione gratuita da sola).
- Copia di prova di Forge in `C:\ForgeSviluppo\forge-prova`, usata solo per la verifica della Fase 0: non è una copia di lavoro del progetto.
