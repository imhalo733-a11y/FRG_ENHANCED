# Mockup del tavolo — bozza 2, approvata

> Approvata dal responsabile il 29/11/2026 per la Fase 3 (Issue #4). Canvas condiviso: https://claude.ai/artifact/ERUgudSWNbxzkknwziDFWu
> Copia dei sorgenti in `docs/mockup/` (formato del canvas di design, apribili in un browser solo dal canvas).
>
> **Azioni delle IA (Issue #68), approvata il 15/12/2026** dopo due giri di modifiche del responsabile: riquadro «IA N ha preso di mira una tua carta» **al centro**, con la carta dell'IA, una freccia rosa verso il bersaglio, un foglio con chi l'ha giocata, il bersaglio e com'è finita, e il pulsante **OK giallo**; non ferma il gioco e si toglie da solo se Forge ti chiede una scelta sul tavolo. Colonna di destra dall'alto: **pila su un tappetino**, foglietto della richiesta, foglio **«Ultime azioni»** (un clic apre tutta la cronistoria, divisa per giri, con la barra per scorrere e la carta al passaggio del mouse). Quando il tuo combattimento salta perché nessuna creatura può attaccare, un foglietto sotto il nastro della fase dice perché. Le foto del mockup sono fatte su una schermata di partita con le illustrazioni delle carte, quindi restano nei file del progetto e non nel repository (niente immagini di carte qui).
>
> **Leggibilità (Issue #13), approvata il 07/12/2026:** tavole «Combattimento con le frecce» e «Animazioni di gioco» dello stesso canvas, copie in `docs/mockup/leggibilita-*.dc.html`. Spiegazione in `docs/CLIENT.md`, sezione «Frecce e movimenti».

## Decisioni

| Tema | Decisione |
| --- | --- |
| Riferimento | Impostazione delle informazioni come i client digitali più puliti (Arena): mano scoperta in basso, avversario in alto con la mano coperta, vita grande accanto al ritratto, grimorio e cimitero di lato, pulsante principale grande in basso a destra con l'azione successiva scritta sotto, carta ingrandita al passaggio del mouse. **Nessun elemento grafico copiato**: cornici, tappeti, ritratti e pulsanti hanno un aspetto nostro |
| 1 contro 1 | Approvato così (schermata «1 contro 1») |
| Commander a 4 | Tre avversari in pannelli compatti (sinistra, di fronte, destra), il campo del giocatore grande in basso; il pannello si ingrandisce al clic per leggere le carte |
| Fasi | **Solo la fase in corso**, sulla linea di centro. Tutte le fasi e gli stop compaiono solo al passaggio del mouse: la pulizia del tavolo viene prima |
| Elementi Commander | Pila, zona di comando con tassa, danni da comandante per avversario, riserva di mana: presenti, da rivedere nella bozza del Commander quando ci arriveremo (Fase 6) |

## Per la Fase 3

Il client spettatore implementa la schermata **1 contro 1** in sola lettura: mani (quella dell'avversario coperta), campo con terre e creature, grimorio e cimitero con il numero di carte, ritratti e vite, fase in corso, pila, carta ingrandita al passaggio del mouse. Pulsanti e richieste arrivano con la Fase 4.
