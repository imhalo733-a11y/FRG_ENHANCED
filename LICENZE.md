# Licenze di FRG_ENHANCED

FRG_ENHANCED è fatto di tre pezzi che girano in **due programmi separati** (`docs/PIANO.md`, sezione 4):
Forge e il ponte girano insieme in Java; il client Godot è un programma a parte che parla con il ponte solo
attraverso messaggi JSON su una connessione locale (WebSocket su `localhost`, formato in `protocol/`).
Per questo le due parti possono avere licenze diverse.

| Parte | Cartella | Licenza | Titolare |
|---|---|---|---|
| Client di gioco (schermate, tavolo, editor dei mazzi, animazioni, simboli di mana disegnati) | `client/` | **Tutti i diritti riservati** (`client/LICENZA.md`) | Daniele Diciolla |
| Caratteri dentro il client | `client/caratteri/` | SIL Open Font License 1.1 (`client/caratteri/FONTI.md`) | Adobe; Indian Type Foundry |
| Suoni dentro il client | `client/suoni/` | CC0 1.0, pubblico dominio (`client/suoni/FONTI.md`) | Kenney Vleugels, Sam Gossner (VSCO 2 CE), Wyzowl (SFX Kit), autori di OpenGameArt |
| Tavoli dipinti dentro il client | `client/tavoli/` | Tutti i diritti riservati, come il client (`client/tavoli/FONTI.md`) | Daniele Diciolla |
| Ponte Java fra Forge e il client | `bridge/` | GPL-3.0 (`COPYING`) | Daniele Diciolla |
| Protocollo dei messaggi | `protocol/` | GPL-3.0 (`COPYING`) | Daniele Diciolla |
| Strumenti, CI, script `.bat`, documenti | `strumenti/`, `.github/`, `docs/`, radice | GPL-3.0 (`COPYING`) | Daniele Diciolla |
| Forge, il motore delle regole | `forge/` (submodule, mai modificato) | GPL-3.0 (`forge/LICENSE`) | il team di Forge |

## Perché il ponte resta GPL-3.0

Il ponte è un pezzo di Forge: usa le sue classi e gira nello stesso programma. La GPL-3.0 di Forge chiede
che un programma così sia distribuito con la stessa licenza e con il codice sorgente. Il codice sorgente del
ponte e di Forge è pubblico in questo repository e su `github.com/Card-Forge/forge`; il pacchetto per Windows
indica il commit esatto di entrambi in `gioco\LICENZE\LICENZE.txt`.

## Il client: tutti i diritti riservati

Dalla versione 0.7.0-alpha.25 il client Godot non è più GPL-3.0. Puoi giocare con il pacchetto che ricevi
dall'autore e leggere il codice qui su GitHub; non puoi copiarlo, modificarlo o ridistribuirlo senza il
permesso scritto dell'autore. Le condizioni complete sono in `client/LICENZA.md`.

Le versioni fino alla **0.7.0-alpha.24 compresa** sono state pubblicate con licenza GPL-3.0: per quelle
copie la GPL resta valida, perché una licenza GPL già concessa non si può ritirare.

## Cose che non sono di nessuno di noi

Magic: The Gathering, i nomi, i testi e le illustrazioni delle carte appartengono a Wizards of the Coast.
Le illustrazioni non sono nel repository né nel pacchetto: il gioco le scarica da Scryfall
(<https://scryfall.com>) mentre giochi. FRG_ENHANCED è gratuito, non commerciale e non ufficiale: non è
affiliato a Wizards of the Coast, a Scryfall né al team di Forge.
