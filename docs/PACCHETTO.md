# Il pacchetto «clicchi e giochi» per Windows

Dalla 0.7.0-alpha.23 (16/12/2026, Issue #95). Richiesta del responsabile per dare il gioco a un amico beta tester: una versione che si apre senza installare nulla (niente Java, Maven, Godot o git), con il registro della partita salvato da solo e un file dove scrivere le idee.

## In una frase

Uno zip da circa 160 MB e 1.300 file: lo si estrae, si apre `GIOCA.exe` e si gioca. `GIOCA.exe` è il programma ufficiale di Godot per Windows, firmato, che apre il client esportato in `GIOCA.pck`; il client avvia da solo il ponte (con il Java che sta nel pacchetto), mostra la rosa dei venti che si riempie di luce mentre Forge carica le carte e chiude il ponte quando si chiude la finestra.

## Cosa c'è dentro

```
FRG_ENHANCED-<versione>\
  GIOCA.exe        Godot 4.7.1 ufficiale per Windows, firmato dagli autori di Godot (non modificato)
  GIOCA.pck        il client esportato, con grafica, suoni e caratteri dentro (Godot lo apre perché ha lo stesso nome)
  LEGGIMI.txt      come si gioca, cosa fare se Windows avvisa, cosa mandare per i problemi
  IDEE.txt         modulo da compilare con idee e problemi
  registri\        i registri delle partite (Telemetria del ponte) e ponte-avvio.log
  gioco\
    ponte.cfg      come GIOCA.exe avvia il ponte (letto da client/script/avvio_ponte.gd)
    VERSION
    runtime\       Java 17 Temurin per Windows ridotto con jlink, programmi firmati (~49 MB, con le DLL di Visual C++)
    ponte\         il ponte e tutte le sue librerie, Forge compreso (~28 MB)
    forge\forge-gui\res\  i dati di Forge che il ponte usa, carte e pedine in due zip
    LICENZE\       licenze e provenienza di ogni parte (quelle di Java in java-licenze.zip)
```

## Come si costruisce

Tutto con la CI, workflow `.github/workflows/pacchetto.yml` (check «Pacchetto»), oppure a mano su Linux con gli stessi script in `strumenti/pacchetto/`:

| File | A cosa serve |
| --- | --- |
| `prepara.sh` | Fa tutto il pacchetto e lo zip: compila il ponte con le librerie, copia i dati di Forge, esporta il client in `GIOCA.pck`, mette il Godot ufficiale come `GIOCA.exe`, aggiunge i testi, le licenze e Java |
| `modello-windows.cfg` | Il modello di esportazione «Windows» di Godot con la funzione `pacchetto`; si copia come `client/export_presets.cfg` solo per esportare `GIOCA.pck` (`.gitignore` esclude quel nome) |
| `dati_forge.py` | Copia `forge/forge-gui/res` senza le parti che il ponte non usa e mette in un solo zip le 34.000 carte e in un altro le 864 pedine |
| `runtime.sh` | Java ridotto per Windows: il `jlink` del JDK Temurin per Linux legge i moduli del JDK Temurin per Windows della stessa versione (scaricati da GitHub); poi rimette i `java.exe`, `javaw.exe`… firmati del JDK per Windows, perché quelli rifatti da `jlink` sono senza firma, e raccoglie le licenze in uno zip |
| `licenze.py` | Elenco delle librerie Java con le loro licenze, e i testi che ciascuna porta con sé |
| `prova-scadenza.sh` | La prova della scadenza, nella `Verifica`: senza rete, orologio del PC avanti o indietro, zip scaduto |
| `prova-memoria.sh` | La prova della memoria data a Java, nella `Verifica`: PC finti da 4, 6 e 16 GB e memoria sconosciuta |
| `comprimi.py` | Lo zip, con la cartella del pacchetto come radice e la cartella vuota `registri\` |
| `prova-windows.ps1` | La prova sulla macchina Windows della CI, firme digitali comprese |
| `ponte.cfg`, `LEGGIMI.txt`, `IDEE.txt`, `LICENZE.txt` | I file che finiscono nel pacchetto (`@VERSIONE@`, `@COMMIT@`, `@DATA@` si sostituiscono; a capo e codifica per il Blocco note) |

A mano, dalla radice del repository, con Forge già compilato nel repository Maven locale e `Godot_v4.7.1-stable_win64.exe` ufficiale scaricato dalle release di Godot (non servono i modelli di esportazione):

```bash
GODOT=/percorso/Godot_v4.7.1-stable_linux.x86_64 GODOT_WINDOWS=/percorso/Godot_v4.7.1-stable_win64.exe \
  strumenti/pacchetto/prepara.sh /tmp/pacchetto
```

## Le scelte, e perché

- **Il client avvia il ponte, non un file .bat.** Un solo file da aprire, niente finestre nere, e il client sa se il ponte è partito: può dire che cosa fare se manca qualcosa. `client/script/avvio_ponte.gd` si attiva solo nel gioco esportato con la funzione `pacchetto`; dal progetto aperto con Godot (`GIOCA.bat` sul PC di sviluppo, la CI) non fa nulla. Il ponte parte con `javaw.exe` (Java senza finestra) e argomenti presi da `gioco\ponte.cfg`.
- **Chiusura.** Chiudendo la finestra il client stacca il collegamento: se c'è una partita in corso il ponte abbandona e chiude il registro (il client aspetta al massimo 3 secondi che sparisca il file `_in-corso`), poi il client ferma il ponte. Se il client si chiudesse di colpo, il ponte si chiude da solo dopo 20 secondi senza client (regola già esistente di `SceltaMazzi`).
- **Messaggi chiari.** `GIOCA.exe` e `GIOCA.pck` senza la cartella `gioco` accanto: «Manca la cartella "gioco"» con le istruzioni. Aperto da dentro lo zip, Windows copia in una cartella temporanea solo `GIOCA.exe`, senza `GIOCA.pck`: si apre la schermata dei progetti di Godot invece del gioco (dal 17/12/2026, vedi «Firma digitale»); il LEGGIMI dice di estrarre lo zip. Java mancante, Java che non parte, ponte che si chiude prima o durante la partita: un cartello che dice che cosa fare e quale file mandare.
- **Console del ponte in un file.** Con `-Dfrg.console=FILE` (`ConsoleSuFile.java`) la console del ponte va in `registri\ponte-avvio.log`: un errore prima della partita, quando il registro non è ancora aperto, resta lì. Il file dell'apertura precedente diventa `ponte-avvio-precedente.log`. Dal 25/12/2026 ci sono anche le righe `[avvio]`, con i millisecondi di ogni tappa: le legge la schermata di caricamento (`docs/CLIENT.md`).
- **Java non passa davanti al gioco (0.7.0-alpha.53).** Su un portatile con 2 core e 4 GB regole, IA e disegno si dividono lo stesso processore. Tre scelte: `Ponte.main` abbassa di un gradino la priorità di tutti i thread di Java; `-XX:CompilerThreadPriority=0` toglie al compilatore interno di Java la priorità più alta, che su Windows prende da solo (sorgente di OpenJDK 17, `compileBroker.cpp` e `os_windows.cpp`); `-Xmx1200m` al posto di `-Xmx3g` mette un tetto alla memoria (oggi lo sceglie il gioco, punto seguente). Nel cloud, dopo un minuto di partita a 4 su 2 processori: da 1107 a 759 MB. Una partita intera a 4 finisce regolarmente con quel tetto.
- **La memoria di Java la decide il gioco (23/12/2026).** Il tetto era `-Xmx1200m` per tutti. Ora in `ponte.cfg` c'è `-Xmx{memoria}m` e `avvio_ponte.gd` calcola il numero a ogni avvio: un quarto della memoria del PC, mai meno di 900 MB né più di 2048; 1200 se il sistema non la dice. Con un numero scritto al posto di `{memoria}` vale quello. Il limite in uso si legge nella prima riga di `registri\ponte-avvio.log` («memoria massima»). Misure nel cloud, Java limitato a 2 processori, partite finite tutte:

  | Partita | Tetto | Memoria occupata da Java | Durata |
  | --- | --- | --- | --- |
  | Commander a 2 | 1200 | 963 MB | 124 s |
  | Commander a 2 | 900 | 771 MB | 121 s |
  | Commander a 2 | 700 | 642 MB | 121 s |
  | Commander a 2 | 500 | 651 MB | 117 s |
  | Commander a 4, 58 turni | 2048 | 1427 MB | 439 s |
  | Commander a 4, 74 turni | 900 | 1175 MB | 479 s |

  Non si scende sotto 900: a 4, dopo 60 turni, i dati della partita da soli ne occupano circa 500, e una partita più lunga con 700 potrebbe fermarsi per memoria finita. Risparmiare altri 130 MB non vale quel rischio.
- **Java ridotto.** `java.se` più i moduli `jdk.*` che servono (rete, zip, lingue it ed en), misurati con `jdeps` sulle librerie del ponte. Il runtime porta `vcruntime140.dll`, `msvcp140.dll` e `ucrtbase.dll`: niente «Visual C++ Redistributable» da installare. Godot per Windows non ne ha bisogno.
- **Dati di Forge alleggeriti, misurando.** Due partite di prova (Commander con l'editor dei mazzi e Commander a 4) seguite con `strace` sui file aperti: Forge non tocca mai modalità Avventura, Conquista, mondi di Quest, musica, grafica di Forge e lingue diverse da italiano e inglese. Si tolgono quelle; la musica Forge la cerca ma regge la cartella mancante. Le carte vanno in `cardsfolder.zip`, come nelle versioni ufficiali di Forge.
- **Pochi file, perché l'estrazione sia veloce (23/12/2026, 0.7.0-alpha.50).** Sul portatile del responsabile (2 core) «Estrai tutto…» era lentissimo, con il processore al massimo e il disco quasi fermo: Windows perde tempo su ogni file, non sui MB. I file erano 7.214, di cui 6.871 dati di Forge; rifatta la misura con `strace`, Forge ne apre 1.849. Quindi:
  - via anche le modalità Quest (restano i mazzi Commander precostruiti), Rogue, Puzzle, Draft e Sealed, i mazzi dell'IA per altri formati, i formati fuori uso e i suoni di Forge;
  - le 864 pedine in un solo zip: le legge la stessa classe delle carte (`CardStorageReader`), che dentro `tokenscripts/` cerca un file chiamato anche lì `cardsfolder.zip`;
  - i 113 testi di licenza di Java in `gioco\LICENZE\java-licenze.zip`.

  Restano 1.289 file. Misura su una macchina Windows di GitHub, con il motore di «Estrai tutto…», l'antivirus acceso e 2 core: da 17,5-19,9 secondi a 6,2-8,8. Sul portatile i secondi saranno di più: conta il rapporto, circa un terzo. `prepara.sh` si ferma se i file superano 1.600.
  - *Scartato*: mettere anche il resto dei dati in un archivio che il gioco apre al primo avvio (234 file). Farebbe risparmiare altri 1,5-4 secondi su quella macchina, ma aggiunge un primo avvio che può interrompersi a metà.
  - *Scartato*: non comprimere di nuovo ciò che è già compresso. Nessun guadagno ripetibile e 6 MB in più.
- **Registri.** Il ponte li scrive in `registri\` accanto a `GIOCA.exe` (`-Dfrg.registri`), uno per partita, come sul PC di sviluppo; si tengono gli ultimi 30.
- **`GIOCA.pck` non è cifrato (16/12/2026).** Godot sa cifrare i file del gioco con una chiave AES, ma solo con modelli di esportazione compilati da sorgente con la stessa chiave dentro (quelli ufficiali non la supportano): una compilazione di Godot per Windows nella CI, da rifare a ogni aggiornamento di Godot. La chiave finirebbe comunque dentro l'eseguibile e si recupera con strumenti noti, e finché il repository è pubblico il codice del client è leggibile su GitHub: cifrare la copia nel pacchetto non protegge niente. Si rivaluta se il client passa in un repository privato; in quel caso la chiave starebbe solo in un secret della CI. La protezione vera del client è la licenza (`client/LICENZA.md`) con il nome dell'autore nel gioco.
- **Firma digitale: si usano programmi già firmati (17/12/2026, 0.7.0-alpha.30).** Sul PC del responsabile il «Controllo intelligente delle app» di Windows 11 (Smart App Control) ha bloccato `GIOCA.exe` della 0.7.0-alpha.29: controlla ogni programma a ogni avvio e lascia partire solo quelli con buona reputazione nel cloud di Microsoft o con una firma digitale valida, senza eccezioni a mano (si potrebbe solo spegnere, e non lo si chiede ai tester). Senza firma erano il modello di esportazione di Godot (il vecchio `GIOCA.exe`) e i `java.exe`/`javaw.exe` che `jlink` rifà; le DLL erano già firmate. Forge originale invece passa perché parte con un Java installato e firmato: il .jar sono dati e non si controlla. Una firma nostra costa e vuole un'identità verificata, quindi si usano programmi firmati da chi li pubblica: `GIOCA.exe` è il Godot ufficiale (firma «Prehensile Tales B.V.», gli autori di Godot) che apre `GIOCA.pck` accanto a sé, e in `runtime\bin` ci sono i programmi firmati del JDK Temurin per Windows (Eclipse Foundation). Costi: l'icona e le proprietà di `GIOCA.exe` sono quelle di Godot (cambiarle romperebbe la firma); è la versione di Godot con il debug, un po' più pesante del modello di esportazione e che scriverebbe «(DEBUG)» nel titolo (`tavolo.gd` lo toglie). La prova di Windows nella CI controlla che ogni `.exe` e `.dll` del pacchetto abbia una firma valida; la macchina della CI non ha Smart App Control acceso, quindi la prova vera resta quella sul PC del responsabile. Se Windows SmartScreen avvisasse lo stesso («Windows ha protetto il PC»), il LEGGIMI spiega «Ulteriori informazioni» → «Esegui comunque».
- **Lo zip scade (23/12/2026, 0.7.0-alpha.48).** Il responsabile non vuole troppe versioni in giro: uno zip funziona per 7 giorni, compreso l'ultimo (ora italiana), poi il cartello d'avvio dice «Questa versione è scaduta. Chiedi a Dani quella nuova. I tuoi mazzi restano» e il ponte non parte. I giorni contano da quando la CI prepara lo zip, non da quando lo si consegna. `prepara.sh` scrive la data in `scadenza.cfg` dentro `GIOCA.pck` e si ferma se non ce la trova; `client/script/scadenza.gd` la controlla solo all'apertura, mai durante una partita.
  - *Che giorno è*: lo dice internet, leggendo l'ora nella risposta di Scryfall, lo stesso sito delle illustrazioni. Al massimo 4 secondi di attesa. La richiesta è in `http`, apposta: in `https` Godot confronta il certificato del sito con l'orologio del PC e, con l'orologio sbagliato, rifiuterebbe la risposta proprio quando serve. Togliere solo quel controllo non basta: Godot non dice più al sito come si chiama e Scryfall rifiuta il collegamento. Non si manda niente di privato.
  - *Senza internet* vale la data del PC. Resta un solo caso in cui si chiude fuori chi può giocare, orologio avanti e niente rete insieme, e il cartello dice come uscirne.
  - *Che cosa non fa*: non è una protezione. Con il repository pubblico e `GIOCA.pck` non cifrato chi vuole la aggira, e senza rete basta spostare indietro l'orologio. Gli zip fino alla 0.7.0-alpha.47 non scadono.
  - *Solo nel client*: il ponte e Forge sono GPL-3.0 e restano senza limiti.
  - *Durata diversa*: su GitHub, Actions, «Pacchetto», «Run workflow», casella dei giorni (da 1 a 60); a mano, `FRG_GIORNI=14` prima di `prepara.sh`.
- **Dove resta qualcosa fuori dal pacchetto.** Impostazioni del client e illustrazioni scaricate in `%APPDATA%\Godot\app_userdata\FRG_ENHANCED`; mazzi salvati in `%APPDATA%\Forge\decks\commander`; cache di Forge in `%LOCALAPPDATA%\Forge`. Il LEGGIMI lo dice.

## La prova su Windows (CI)

Il job «windows» del workflow fa quello che farà chi riceve lo zip, su una macchina Windows vera di GitHub:

1. estrae lo zip con lo strumento di Windows in una cartella con uno spazio e una lettera accentata nel nome;
2. controlla che ogni `.exe` e `.dll` del pacchetto abbia una firma digitale valida;
3. apre `GIOCA.exe` con `GIOCA.pck` ma senza la cartella `gioco`: deve dire che cosa manca;
4. apre `GIOCA.exe` con il pilota automatico (mazzi semplici): il client avvia il ponte con il Java del pacchetto, la partita finisce, il registro è in `registri\`, il ponte si chiude con il client;
5. lo riapre per una partita Commander passando dall'editor dei mazzi: mazzi salvati, `ponte-avvio-precedente.log` conservato. Il gioco crede di stare su un portatile da 4 GB e Java riceve 900 MB;
6. lo riapre con la scadenza anticipata a ieri: deve dire che è scaduto e non avviare il ponte. In almeno un'apertura la data deve essere arrivata davvero da internet.

La macchina della CI ha già Java e Visual C++: che il pacchetto non ne abbia bisogno lo garantiscono il controllo delle DLL in `runtime.sh` e il fatto che il ponte parte dal Java del pacchetto (`ponte-avvio.log` dice «Java 17.0.21»).

Lo zip si scarica dall'esecuzione del workflow, come artifact non compresso, per 3 giorni (dal 23/12/2026, prima 30: il repository è pubblico e chiunque abbia un account GitHub può scaricarlo; il responsabile non vuole troppe versioni in giro). Non è una «release» pubblica: darlo ad altre persone è una decisione del responsabile (`EMERGENCY.md`, sezione 5).

## Limiti noti

- Solo Windows 10 e 11 a 64 bit.
- Le illustrazioni vogliono internet (Scryfall); senza, le carte restano senza disegno.
- Un aggiornamento è un nuovo zip: niente aggiornamento automatico (i mazzi salvati restano, sono fuori dal pacchetto).
