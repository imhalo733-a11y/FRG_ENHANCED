# Caratteri del client: fonti e licenze

Source Sans 3 e Kalam: scelti dal responsabile il 10/12/2026 per lo stile «Tavolo di casa» (docs/STILE_GRAFICO.md, sezione 2.4), che si abbandona. Alegreya e Alegreya Sans: i caratteri del mockup del tavolo 3D (docs/STILE_GRAFICO.md, sezione 3bis), dalla 0.7.0-alpha.35. Entrambe le famiglie hanno licenza **SIL Open Font License 1.1**: uso, modifica e distribuzione liberi, anche insieme a codice GPL, purché la licenza resti accanto ai file e il carattere non si venda da solo.

| File | Dove si usa | Famiglia e autore | Fonte | SHA-256 |
| --- | --- | --- | --- | --- |
| `SourceSans3-Regular.ttf` | tutta l'interfaccia (carattere predefinito del progetto) | Source Sans 3, Adobe | <https://github.com/adobe-fonts/source-sans> ramo `release`, cartella `TTF` | `4644c81b86ec9caaa76b634889968ed3c4f4f52f054855933acc7c2b21e53b0f` |
| `SourceSans3-Semibold.ttf` | pulsanti, nomi, testo «in grassetto» | Source Sans 3, Adobe | come sopra | `a3f4f8dcf343a8f24dc61951de93f3ba1558b15cd250ba24af8a40e957081b7d` |
| `Kalam-Regular.ttf` | nastro dei turni | Kalam, Indian Type Foundry | <https://github.com/google/fonts> cartella `ofl/kalam` | `57cecb63d4608019371954274ae1d8c397764debd5b19d4a33c1efa4dc923c0b` |
| `Kalam-Bold.ttf` | numeri del segnapunti (vita, danni da comandante) | Kalam, Indian Type Foundry | come sopra | `2f6576601db015d4f6c08678120277fc8510b98c06e932ce7a6a9cbff4cbdded` |
| `Alegreya-Variabile.ttf` | tavolo 3D: nomi, titoli, numeri, «Passa» (pesi 700 e 800 da un solo file variabile) | Alegreya, Huerta Tipográfica | <https://github.com/google/fonts> file `ofl/alegreya/Alegreya[wght].ttf` | `ba5564634b93a8f8ba57b48cd4f1ae7417d2b4656fbac779028679b00de3cf12` |
| `AlegreyaSans-Regular.ttf` | tavolo 3D: tutti i testi (carattere della finestra con il tavolo 3D acceso) | Alegreya Sans, Huerta Tipográfica | <https://github.com/google/fonts> cartella `ofl/alegreyasans` | `8fab634196007afca839f1e5a6fb300976daff55d8528b590ef032f01b14ea10` |
| `AlegreyaSans-Medium.ttf` | tavolo 3D: sottotitolo di «Passa» | Alegreya Sans, Huerta Tipográfica | come sopra | `4b89fe7804fd1485ec2757795a53ffdb66e1206dd56f844c2d72b3c944815b43` |
| `AlegreyaSans-Bold.ttf` | tavolo 3D: pulsanti, «grassetto» | Alegreya Sans, Huerta Tipográfica | come sopra | `a3055a1893759bdbd7504bb22abc583769e7974c49353176eac0b03792c9fb8e` |

Testi delle licenze: `OFL-SourceSans3.md`, `OFL-Kalam.txt`, `OFL-Alegreya.txt` e `OFL-AlegreyaSans.txt`.

Regola dello stile «Tavolo di casa» (tavolo classico): Kalam **solo** dove al tavolo si scriverebbe a mano (segnapunti e nastro dei turni), tutto il resto Source Sans 3. Tavolo 3D: Alegreya per nomi, titoli e numeri, Alegreya Sans per il resto.
