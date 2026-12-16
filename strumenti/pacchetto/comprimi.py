#!/usr/bin/env python3
# FRG_ENHANCED — lo zip del pacchetto Windows (docs/PACCHETTO.md). Licenza GPL-3.0.
#
# Comprime CARTELLA in ZIP con la cartella stessa come radice (chi estrae trova FRG_ENHANCED-<versione>\),
# tenendo anche le cartelle vuote (registri\) e i nomi in UTF-8. Nessun programma esterno: va su Windows e Linux.
# Uso: comprimi.py CARTELLA ZIP
import os
import sys
import zipfile


def main() -> int:
    if len(sys.argv) != 3:
        print("Uso: comprimi.py CARTELLA ZIP", file=sys.stderr)
        return 2
    cartella, uscita = os.path.abspath(sys.argv[1]), sys.argv[2]
    base = os.path.dirname(cartella)
    file = 0
    with zipfile.ZipFile(uscita, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for dove, sottocartelle, nomi in os.walk(cartella):
            sottocartelle.sort()
            relativa = os.path.relpath(dove, base).replace(os.sep, "/")
            z.write(dove, relativa + "/")  # anche le cartelle vuote, come registri/
            for nome in sorted(nomi):
                z.write(os.path.join(dove, nome), relativa + "/" + nome)
                file += 1
    print(f"{uscita}: {file} file, {os.path.getsize(uscita) / (1024 * 1024):.0f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
