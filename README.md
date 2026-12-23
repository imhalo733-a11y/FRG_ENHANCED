# FRG_ENHANCED

Client grafico desktop **non ufficiale** per [Forge](https://github.com/Card-Forge/forge), il motore di regole open source per Magic: The Gathering.

Forge gioca la partita e resta intatto; un ponte Java traduce le sue richieste in messaggi JSON; un client [Godot](https://godotengine.org) le disegna. L'obiettivo è un'interfaccia chiara, che chi conosce le regole base capisca senza manuale, a partire dal formato Commander.

- Che cosa è in corso: [`docs/STATO_PROGETTO.md`](docs/STATO_PROGETTO.md). Che cosa è cambiato: [`CHANGELOG.md`](CHANGELOG.md).
- Piano, architettura e fasi: [`docs/PIANO.md`](docs/PIANO.md).
- Come si lavora sul repository: [`docs/PIPELINE_SVILUPPO.md`](docs/PIPELINE_SVILUPPO.md), [`AGENTS.md`](AGENTS.md).

## Struttura

| Cartella | Contenuto |
| --- | --- |
| `forge/` | Forge come submodule Git, mai modificato |
| `bridge/` | Ponte Java: Forge senza finestre, JSON su WebSocket ([`docs/PONTE.md`](docs/PONTE.md)) |
| `client/` | Client Godot: il tavolo ([`docs/CLIENT.md`](docs/CLIENT.md), con le istruzioni per avviarlo su Windows) |
| `protocol/` | Formato dei messaggi JSON tra ponte e client |
| `docs/` | Piano, stato del progetto, pipeline, mockup |

Dopo il clone: `git submodule update --init --depth 1`.

## Avvertenze

Progetto gratuito e non commerciale. Non è affiliato a Wizards of the Coast né al team di Forge. Magic: The Gathering, i nomi, i testi e le illustrazioni delle carte appartengono a Wizards of the Coast.

## Licenza

Due licenze, una per parte (dettagli in [`LICENZE.md`](LICENZE.md)):

- **client Godot** (`client/`): © 2026 Daniele Diciolla, **tutti i diritti riservati** ([`client/LICENZA.md`](client/LICENZA.md)); fino alla 0.7.0-alpha.24 compresa era GPL-3.0;
- **ponte Java, protocollo, strumenti e documenti**: GNU General Public License v3.0, la stessa di Forge ([`COPYING`](COPYING)).
