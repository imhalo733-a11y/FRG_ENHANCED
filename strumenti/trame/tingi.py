#!/usr/bin/env python3
# FRG_ENHANCED — prepara le trame di client/trame/ (strumento di sviluppo, GPL-3.0).
#
# Scarica le foto originali (licenza CC0) da ambientCG e Poly Haven, ne tiene solo la grana
# e la tinge con il colore del materiale in client/script/stile.gd: così il legno resta il nostro noce,
# il tappetino il nostro neoprene e la carta il nostro foglio. Fonti e licenze: client/trame/FONTI.md.
#
# Non fa parte del gioco né della CI: serve solo a rifare o cambiare una trama.
# Richiede Python 3 con Pillow e NumPy. Uso, dalla radice del repository:
#   python3 strumenti/trame/tingi.py
import io
import json
import sys
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

RADICE = Path(__file__).resolve().parents[2]
USCITA = RADICE / "client" / "trame"

# nome del file: (sito, materiale, colore di stile.gd, forza della grana)
TRAME = {
    "legno.jpg": ("ambientcg", "Wood051", "LEGNO", 0.9),
    "tappetino.jpg": ("polyhaven", "denim_fabric_05", "TAPPETINO", 1.6),
    "carta.jpg": ("ambientcg", "Paper001", "FOGLIO", 2.0),
}


def colore_di_stile(nome: str) -> np.ndarray:
    testo = (RADICE / "client" / "script" / "stile.gd").read_text(encoding="utf-8")
    for riga in testo.splitlines():
        if riga.startswith(f"const {nome} := Color(\"#"):
            esa = riga.split('"#')[1][:6]
            return np.array([int(esa[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)
    sys.exit(f"colore {nome} non trovato in stile.gd")


def scarica(url: str) -> bytes:
    richiesta = urllib.request.Request(url, headers={"User-Agent": "FRG_ENHANCED-trame"})
    with urllib.request.urlopen(richiesta, timeout=120) as r:
        return r.read()


def foto_originale(sito: str, materiale: str) -> Image.Image:
    if sito == "ambientcg":
        archivio = zipfile.ZipFile(io.BytesIO(scarica(f"https://ambientcg.com/get?file={materiale}_1K-JPG.zip")))
        nome = next(n for n in archivio.namelist() if n.endswith("_Color.jpg"))
        return Image.open(io.BytesIO(archivio.read(nome)))
    file = json.loads(scarica(f"https://api.polyhaven.com/files/{materiale}"))
    return Image.open(io.BytesIO(scarica(file["Diffuse"]["1k"]["jpg"]["url"])))


def tingi(foto: Image.Image, colore: np.ndarray, forza: float) -> Image.Image:
    grana = np.asarray(foto.convert("L"), dtype=np.float32)
    grana = 1.0 + (grana / grana.mean() - 1.0) * forza
    return Image.fromarray(np.clip(grana[..., None] * colore, 0, 255).astype(np.uint8))


for file, (sito, materiale, colore, forza) in TRAME.items():
    tingi(foto_originale(sito, materiale), colore_di_stile(colore), forza).save(USCITA / file, quality=88)
    print(f"{file}: {sito} {materiale}, colore {colore}, forza {forza}")
