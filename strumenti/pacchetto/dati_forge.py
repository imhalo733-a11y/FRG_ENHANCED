#!/usr/bin/env python3
# FRG_ENHANCED — dati di Forge per il pacchetto Windows (docs/PACCHETTO.md). Licenza GPL-3.0.
#
# Copia forge/forge-gui/res nel pacchetto lasciando fuori le parti che il ponte non usa mai (modalità di Forge che
# FRG_ENHANCED non ha, musica, grafica dell'interfaccia di Forge, lingue diverse da italiano e inglese) e mette le
# carte (oltre 34.000 file piccoli) in un solo cardsfolder.zip, come fanno le versioni ufficiali di Forge
# (forge-core CardStorageReader legge res/cardsfolder/cardsfolder.zip). Così lo zip del pacchetto si estrae in
# fretta anche con «Estrai tutto…» di Windows, che con decine di migliaia di file impiega minuti.
#
# Cosa si toglie l'abbiamo misurato, non indovinato: due partite di prova (Commander con l'editor dei mazzi e
# Commander a 4) seguite con strace sui file aperti da Forge non toccano mai le cartelle escluse qui sotto.
#
# Uso: dati_forge.py ORIGINE DESTINAZIONE   (ORIGINE = forge/forge-gui/res)
import os
import shutil
import sys
import zipfile

# Cartelle intere che il ponte non usa (percorsi relativi a res/)
ESCLUSE = {
    "adventure",      # modalità Avventura (157 MB, quasi 6.000 file)
    "conquest",       # modalità Conquista planare
    "quest/world",    # mondi della modalità Quest (7.800 file); i mazzi Commander precostruiti sono in quest/commanderprecons
    "music",          # musica dell'interfaccia di Forge: il client ha i suoi suoni; Forge regge la cartella mancante
    "skins",          # grafica dell'interfaccia desktop di Forge
}
# Lingue: il gioco parla italiano (testi di Forge in it-IT) e si appoggia all'inglese
LINGUE_TENUTE = ("it-IT", "en-US")


def esclusa(relativo: str) -> bool:
    relativo = relativo.replace(os.sep, "/")
    for e in ESCLUSE:
        if relativo == e or relativo.startswith(e + "/"):
            return True
    if relativo.startswith("languages/") and "/" not in relativo[len("languages/"):]:
        nome = relativo[len("languages/"):]
        return not any(l in nome for l in LINGUE_TENUTE)
    return False


def main() -> int:
    if len(sys.argv) != 3:
        print("Uso: dati_forge.py ORIGINE DESTINAZIONE", file=sys.stderr)
        return 2
    origine, destinazione = sys.argv[1], sys.argv[2]
    if not os.path.isdir(os.path.join(origine, "cardsfolder")):
        print(f"Non trovo {origine}/cardsfolder: il submodule forge/ è inizializzato?", file=sys.stderr)
        return 1
    if os.path.exists(destinazione):
        shutil.rmtree(destinazione)
    copiati = esclusi = 0
    carte = []
    for cartella, sottocartelle, file in os.walk(origine):
        sottocartelle.sort()
        relativa = os.path.relpath(cartella, origine)
        relativa = "" if relativa == "." else relativa
        if relativa and esclusa(relativa):
            sottocartelle[:] = []
            esclusi += sum(len(f) for _, _, f in os.walk(cartella))
            continue
        for nome in sorted(file):
            percorso = os.path.join(relativa, nome)
            if esclusa(percorso):
                esclusi += 1
                continue
            if percorso.replace(os.sep, "/").startswith("cardsfolder/"):
                carte.append(percorso)
                continue
            arrivo = os.path.join(destinazione, percorso)
            os.makedirs(os.path.dirname(arrivo), exist_ok=True)
            shutil.copy2(os.path.join(origine, percorso), arrivo)
            copiati += 1
    # Le carte: dentro lo zip i nomi sono relativi a cardsfolder/ (per esempio «a/abundance.txt»)
    os.makedirs(os.path.join(destinazione, "cardsfolder"), exist_ok=True)
    zip_carte = os.path.join(destinazione, "cardsfolder", "cardsfolder.zip")
    with zipfile.ZipFile(zip_carte, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for percorso in carte:
            nome = os.path.relpath(percorso, "cardsfolder").replace(os.sep, "/")
            z.write(os.path.join(origine, percorso), nome)
    print(f"Dati di Forge: {copiati} file copiati, {len(carte)} carte in cardsfolder.zip "
          f"({os.path.getsize(zip_carte) // (1024 * 1024)} MB), {esclusi} file lasciati fuori")
    return 0


if __name__ == "__main__":
    sys.exit(main())
