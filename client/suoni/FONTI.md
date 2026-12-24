# Suoni del tavolo: fonti e licenze

I suoni della tabella sono di **Kenney Vleugels (kenney.nl)**, licenza **Creative Commons Zero (CC0 1.0)**: uso libero, anche commerciale, senza obbligo di citazione (la citiamo lo stesso). Testo della licenza: <https://creativecommons.org/publicdomain/zero/1.0/>.

| File | Quando suona | Pacchetto Kenney | File originale | SHA-256 |
| --- | --- | --- | --- | --- |
| `pesca.ogg` | peschi una carta | Casino Audio 1.1 | `cardSlide1.ogg` | `006cf9822d15d7063f8899e56041f41646df30adb6fbd8b974ee5d5420012690` |
| `gioca.ogg` | giochi una carta | Casino Audio 1.1 | `cardPlace1.ogg` | `d8f26c33a665dcbdcc6f632f6050bc9dd548feb0d4942d4547615926d3926810` |
| `gioca_ia.ogg` | l'IA gioca una carta | Casino Audio 1.1 | `cardPlace3.ogg` | `1d988631a6e5201ed1bb0d728f2e43a3ec79401258426858793598044ac95841` |
| `tappa.ogg` | una carta si tappa | UI Audio | `click3.ogg` | `e3e7fc7ccd9c5cfdf77bffa05aee10d4973812076c76dc889ba2b16ea434127f` |
| `attacco.ogg` | una creatura va all'attacco | RPG Audio 1.0 | `knifeSlice.ogg` | `4cd96dc630bed9840c15f1dd2306da2cc56a4da26a5d3f1a03c5a7265ac5e54f` |
| `danno.ogg` | un giocatore perde vita | Impact Sounds | `impactPunch_heavy_000.ogg` | `b33a8f14068aec24ec69ba85e5e87fdc41228975f6a1a3e44a6e7d6fc3d9f8d8` |
| `muore.ogg` | una creatura va al cimitero | Impact Sounds | `impactSoft_heavy_000.ogg` | `49e7ca88743fca974bb8676ea138b751cfd8f9033b5e7af8736c2a215d6edbc1` |

Provenienza: kenney.nl non è raggiungibile dall'ambiente cloud di sviluppo, quindi i file sono stati presi, con il nome originale di Kenney, da copie pubbliche su GitHub degli stessi pacchetti (`pigdevstudio/godot-sandbox` per Casino Audio e RPG Audio, `iree-gd/iree.gd` per Impact Sounds e UI Audio). Sono Ogg Vorbis come gli originali (44,1 kHz; RPG Audio 48 kHz). Chi vuole verificarli può scaricare i pacchetti da kenney.nl e confrontare l'impronta SHA-256.

Dal 0.3.0-alpha.6 l'attacco è un fendente di lama (RPG Audio) al posto del ventaglio di carte (Casino Audio `cardFan1.ogg`), bocciato alla prova perché non faceva pensare a un attacco. Rispetto al mockup approvato: il tocco del tappare da UI Audio invece che da Interface Sounds. Stessa licenza.

Niente suoni di MTG Arena, neanche rifatti a orecchio.

## Suoni montati da noi

Montati il 24/12/2026 sovrapponendo registrazioni **CC0 1.0** di altri, tagliate, cambiate di altezza e con un'eco. Ogg Vorbis, 44,1 kHz.

| File | Quando suona | Da che cosa è fatto | SHA-256 |
| --- | --- | --- | --- |
| `aria.ogg` | un attimo prima che una creatura da 6 in su tocchi il tavolo o colpisca | un fruscio di SFX Kit (Wyzowl), `whoosh-medium-hard` | `f538da52e3f754cc8d41e4a37998f7833b280965cc1bc0eff1cf45b130cc5f30` |
| `schianto.ogg` | una creatura da 6 in su tocca il tavolo o colpisce | Kenney, RPG Audio (`doorClose_4`, `bookPlace1`, `bookPlace2`, `dropLeather`) e Impact Sounds (`impactPlank_medium_000`); OpenGameArt (`ground_slam-5`) | `9c1dab8d78c9ead619b76258fb2bd73e3a37abbfc2456c3cb284193f19f841f5` |
| `comandante.ogg` | un comandante lanciato tocca il tavolo | orchestra VSCO 2 Community Edition di Sam Gossner / Versilian Studios: corni, tromboni, tuba e violoncelli, in minore (versione «cupa», scelta dal responsabile); sotto, colpi di Kenney (`impactMining_000`, `explosionCrunch_002`) e OpenGameArt (`ground_slam-2`) | `3119a91f6208731e7fc7be10234c4f762392790dcdbafac3a570f7cff3512626` |

Le note le abbiamo scelte noi: non è la musica di nessuno. Le registrazioni vengono da copie su npm, perché i siti originali non sono raggiungibili dall'ambiente cloud: `game-sound-effects` 0.2 (Kenney e OpenGameArt; i nomi `ground_slam` sono i suoi), `@fastmotion/sfx` 0.7.0 (SFX Kit), `@minicut/music-samples-1` e `-2` 1.0.0 (VSCO). La licenza CC0 è quella dichiarata nei pacchetti.
