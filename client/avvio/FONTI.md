# Schermata di caricamento: provenienza

Le immagini sono **originali di questo progetto**: è la rosa dei venti dei nostri tavoli dipinti (`client/tavoli/FONTI.md`), ridipinta da un programma scritto apposta (25/12/2026). Non contengono foto, trame prese da altri, immagini uscite da un generatore IA né marchi. Licenza: quella del client (`client/LICENZA.md`).

| File | Che cosa c'è |
| --- | --- |
| `spenta.webp` | la rosa sulla pietra, senza luce |
| `accesa.webp` | il metallo pieno di luce; il resto è trasparente |
| `alone.webp` | quanta luce si spande sulla pietra attorno al metallo |
| `soglia.res` | a che punto del caricamento si accende ogni pixel, da 0 a 65535 (rosso × 256 + verde). Non è un webp perché la compressione cambierebbe i numeri |
| `avvio.png` | la foto della schermata con la rosa spenta, per il primo istante: la rifà `strumenti/immagine-avvio.gd` |

Come si usano: `docs/CLIENT.md`, «La schermata di caricamento». Il programma che le dipinge lo conserva il responsabile, fuori dal repository.
