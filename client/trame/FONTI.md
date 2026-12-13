# Trame del tavolo: fonti e licenze

Scelte dal responsabile l'11/12/2026 per lo stile «Tavolo di casa» (docs/STILE_GRAFICO.md, sezione 2.5). Tutte le foto originali hanno licenza **CC0** (pubblico dominio): uso, modifica e distribuzione liberi, anche insieme a codice GPL, senza obbligo di citazione. Le citiamo comunque, per sapere da dove viene ogni file.

| File | Dove si usa | Foto originale | Fonte | SHA-256 |
| --- | --- | --- | --- | --- |
| `legno.jpg` | il tavolo sotto ogni cosa (`Casa.Legno`) | Wood051, ambientCG | <https://ambientcg.com/view?id=Wood051> | `28ef0b68ed496297ec08210229159fa8e0f7af257553ab1e12261a71afc17cc4` |
| `tappetino.jpg` | tappetini, finestre e pannelli a tappetino (`Casa.Tappetino`) | Denim Fabric 05, Poly Haven (foto di colormass, elaborazione di Rico Cilliers) | <https://polyhaven.com/a/denim_fabric_05> (licenza: <https://polyhaven.com/license>) | `2760502e486bec26c6e21661f306a8ccd7a0848244eee26715b19e3602b1315b` |
| `carta.jpg` | segnapunti, «Tocca a te», nastro della fase (`Casa.Foglio`, `Casa.Nastro`) | Paper001, ambientCG | <https://ambientcg.com/view?id=Paper001> | `cdeefc01b8c07c74ead6d7d4cf595c03062a4b7427ed7a38c09ff438422db205` |

**Non sono le foto originali.** `strumenti/trame/tingi.py` scarica la versione 1K, ne tiene solo la grana (scala di grigi) e la tinge con il colore del materiale in `client/script/stile.gd`: `LEGNO`, `TAPPETINO`, `FOGLIO`. La «forza» della grana è nello script (legno 0,9, tappetino 1,6, carta 2,0). Lo script rifà esattamente questi tre file: se si cambia uno di quei colori, va rilanciato.
