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

## Suoni fatti da noi

Generati con un programma, da onde e rumore, senza registrazioni né campioni di altri (24/12/2026). Ogg Vorbis, 44,1 kHz.

| File | Quando suona | SHA-256 |
| --- | --- | --- |
| `tonfo.ogg` | una creatura da 6 in su tocca il tavolo o colpisce | `c09bb60d590fce28c6c081112e8d660360e61a5585c92221cf38e2a13e46847d` |
| `comandante.ogg` | un comandante lanciato tocca il tavolo: lo stesso tonfo con un'eco di bronzo | `94179a52eb1a6551224b021efe599eeeb2c4bca9bb39e5c413d207e8d273ea7d` |
