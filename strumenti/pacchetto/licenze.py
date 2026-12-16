#!/usr/bin/env python3
# FRG_ENHANCED — licenze delle librerie Java del pacchetto Windows (docs/PACCHETTO.md). Licenza GPL-3.0.
#
# Per ogni .jar della cartella del ponte scrive nell'elenco il nome, la versione e la licenza dichiarata nel suo
# pom.xml (META-INF/maven/.../pom.xml), e copia i file di licenza e avviso che il .jar porta con sé
# (META-INF/LICENSE*, NOTICE*), così ogni libreria redistribuita ha accanto le sue condizioni.
#
# Uso: licenze.py CARTELLA_JAR CARTELLA_LICENZE
import os
import re
import sys
import zipfile


def licenze_dal_pom(testo: str) -> list:
    blocco = re.search(r"<licenses>(.*?)</licenses>", testo, re.S)
    if not blocco:
        return []
    return [re.sub(r"\s+", " ", n).strip() for n in re.findall(r"<name>(.*?)</name>", blocco.group(1), re.S)]


def main() -> int:
    if len(sys.argv) != 3:
        print("Uso: licenze.py CARTELLA_JAR CARTELLA_LICENZE", file=sys.stderr)
        return 2
    cartella_jar, uscita = sys.argv[1], sys.argv[2]
    librerie = os.path.join(uscita, "librerie")
    os.makedirs(librerie, exist_ok=True)
    righe = []
    for nome in sorted(os.listdir(cartella_jar)):
        if not nome.endswith(".jar"):
            continue
        licenze, copiati, coordinate = [], 0, []
        with zipfile.ZipFile(os.path.join(cartella_jar, nome)) as z:
            for voce in z.namelist():
                base = os.path.basename(voce)
                if voce.startswith("META-INF/maven/") and base == "pom.xml":
                    licenze += licenze_dal_pom(z.read(voce).decode("utf-8", "replace"))
                elif voce.startswith("META-INF/maven/") and base == "pom.properties":
                    valori = dict(r.split("=", 1) for r in z.read(voce).decode("utf-8", "replace").splitlines()
                                  if "=" in r and not r.startswith("#"))
                    coordinate.append(f"{valori.get('groupId', '?')}:{valori.get('artifactId', '?')}:{valori.get('version', '?')}")
                elif voce.startswith("META-INF/") and re.match(r"(?i)(LICEN[CS]E|NOTICE|COPYING)", base) and not voce.endswith("/"):
                    arrivo = os.path.join(librerie, nome[:-4], voce[len("META-INF/"):].replace("/", "_"))
                    os.makedirs(os.path.dirname(arrivo), exist_ok=True)
                    with open(arrivo, "wb") as f:
                        f.write(z.read(voce))
                    copiati += 1
        dichiarata = "; ".join(dict.fromkeys(licenze)) if licenze else "licenza nel progetto della libreria"
        maven = f" [Maven {coordinate[0]}]" if len(coordinate) == 1 else ""
        righe.append(f"{nome}{maven}\t{dichiarata}" + (f"\t(testo in librerie\\{nome[:-4]})" if copiati else ""))
    with open(os.path.join(uscita, "LIBRERIE_JAVA.txt"), "w", encoding="utf-8", newline="\r\n") as f:
        f.write("Librerie Java nella cartella gioco\\ponte, con la licenza dichiarata da ciascuna.\n")
        f.write("Forge (forge-*.jar) e il ponte (frg-bridge-*.jar) sono GPL-3.0: vedi GPL-3.0.txt.\n\n")
        f.write("\n".join(righe) + "\n")
    print(f"Licenze: {len(righe)} librerie elencate in {uscita}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
