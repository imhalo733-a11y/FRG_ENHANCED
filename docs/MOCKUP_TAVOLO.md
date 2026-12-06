# Mockup del tavolo — bozza 2, approvata

> Approvata dal responsabile il 29/11/2026 per la Fase 3 (Issue #4). Canvas condiviso: https://claude.ai/artifact/ERUgudSWNbxzkknwziDFWu
> Copia dei sorgenti in `docs/mockup/` (formato del canvas di design, apribili in un browser solo dal canvas).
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
