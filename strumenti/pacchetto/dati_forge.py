#!/usr/bin/env python3
# FRG_ENHANCED — dati di Forge per il pacchetto Windows (docs/PACCHETTO.md). Licenza GPL-3.0.
#
# Copia forge/forge-gui/res nel pacchetto lasciando fuori le parti che il ponte non usa mai (modalità di Forge che
# FRG_ENHANCED non ha, musica, grafica dell'interfaccia di Forge, lingue diverse da italiano e inglese) e mette in un
# solo file le carte (oltre 34.000 file piccoli) e le pedine (oltre 800). Per «Estrai tutto…» di Windows conta il
# numero dei file, non i MB: ogni file in meno accorcia l'estrazione (docs/PACCHETTO.md).
#
# Per le carte cardsfolder/cardsfolder.zip è quello delle versioni ufficiali di Forge. Le pedine le legge la stessa
# classe (forge-core CardStorageReader), che cerca quello stesso nome di zip dentro tokenscripts/.
#
# Cosa si toglie l'abbiamo misurato, non indovinato: due partite di prova (Commander con l'editor dei mazzi e
# Commander a 4) seguite con strace sui file aperti da Forge non toccano mai le cartelle escluse qui sotto, e nel
# codice di Forge le leggono solo le modalità che FRG_ENHANCED non ha.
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
    # Modalità Quest: tutto tranne quest/commanderprecons, i mazzi Commander precostruiti
    "quest/world", "quest/duels", "quest/precons", "quest/themes", "quest/challenges", "quest/bazaar",
    "rogue",          # modalità Rogue Commander
    "puzzle",         # modalità Puzzle
    "draft", "cube",  # Draft e Sealed
    "geneticaidecks",  # mazzi dell'IA per i formati a 60 carte
    "formats/Archived", "formats/Block",  # formati fuori uso: Forge li legge solo con LOAD_ARCHIVED_FORMATS, spenta
    "sound",          # suoni dell'interfaccia di Forge: il client ha i suoi
    "music",          # musica dell'interfaccia di Forge: il client ha i suoi suoni; Forge regge la cartella mancante
    "skins",          # grafica dell'interfaccia desktop di Forge
}
# Lingue: il gioco parla italiano (testi di Forge in it-IT) e si appoggia all'inglese
LINGUE_TENUTE = ("it-IT", "en-US")
# Cartelle di script che CardStorageReader legge anche da un solo zip, con questo nome in tutti e due i casi
IN_UNO_ZIP = ("cardsfolder", "tokenscripts")
NOME_ZIP = "cardsfolder.zip"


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
    script = {cartella: [] for cartella in IN_UNO_ZIP}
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
            prima = percorso.replace(os.sep, "/").split("/")[0]
            if prima in script:
                script[prima].append(percorso)
                continue
            arrivo = os.path.join(destinazione, percorso)
            os.makedirs(os.path.dirname(arrivo), exist_ok=True)
            shutil.copy2(os.path.join(origine, percorso), arrivo)
            copiati += 1
    # Dentro lo zip i nomi sono relativi alla cartella (per esempio «a/abundance.txt»)
    for nome_cartella, percorsi in script.items():
        os.makedirs(os.path.join(destinazione, nome_cartella), exist_ok=True)
        with zipfile.ZipFile(os.path.join(destinazione, nome_cartella, NOME_ZIP), "w",
                             zipfile.ZIP_DEFLATED, compresslevel=9) as z:
            for percorso in percorsi:
                z.write(os.path.join(origine, percorso), os.path.relpath(percorso, nome_cartella).replace(os.sep, "/"))
    print(f"Dati di Forge: {copiati} file copiati, {len(script['cardsfolder'])} carte e "
          f"{len(script['tokenscripts'])} pedine in due zip, {esclusi} file lasciati fuori")
    return 0


if __name__ == "__main__":
    sys.exit(main())
