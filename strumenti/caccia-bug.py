#!/usr/bin/env python3
"""FRG_ENHANCED — caccia ai bug con molte partite automatiche (GPL-3.0).

Gioca partite Commander vere (ponte + client senza grafica) con mazzi precostruiti sempre diversi, poi riassume i
registri. Non è la prova della CI (strumenti/prova-partite.sh): serve a trovare difetti nuovi, quindi un «da guardare»
va letto, non è per forza un bug.

Uso, dalla radice del repository, con Forge e il ponte già compilati e il client già importato:
  GODOT=godot strumenti/caccia-bug.py --partite 20                    a 2, pilota prudente
  GODOT=godot strumenti/caccia-bug.py --partite 20 --caso             a 2, pilota a caso: prova tutto ciò che è valido
  GODOT=godot strumenti/caccia-bug.py --partite 4 --giocatori 4       a 4
  GODOT=godot strumenti/caccia-bug.py --partite 1 --seme 30001 --caso --mazzi "The Host of Mordor [LTC] [2023];Seize Control [C15] [2015]"
Il seme ripete i mazzi e le scelte del pilota a caso; le partite a 4 possono comunque cambiare (docs/PONTE.md).
"""
import argparse
import collections
import os
import pathlib
import queue
import random
import re
import subprocess
import threading
import time

RADICE = pathlib.Path(__file__).resolve().parent.parent
# Controlli di copertura della prova: in una partita corta o sfortunata non riescono, e non sono difetti
SFORTUNA = re.compile("non ha mai attaccato|mai lanciato il comandante|nessuna magia lanciata|nessuna terra giocata|"
                      "suono mai partito|animazione mai partita|nella pila 0 volte, sparita 0 volte|"
                      "nessuna riga «lancia» del pilota")


def argomenti():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--partite", type=int, default=10)
    a.add_argument("--giocatori", type=int, choices=(2, 3, 4), default=2)
    a.add_argument("--insieme", type=int, default=3, help="quante partite alla volta")
    a.add_argument("--seme", type=int, default=1000, help="seme della prima; le altre a seguire")
    a.add_argument("--mazzi", help="mazzi scelti, separati da «;» (il primo è il tuo)")
    a.add_argument("--caso", action="store_true", help="pilota a caso, con priorità completa")
    a.add_argument("--cartella", type=pathlib.Path, default=pathlib.Path("/tmp/frg-caccia"))
    a.add_argument("--solo-riassunto", action="store_true", help="rilegge una cartella senza giocare")
    return a.parse_args()


def classpath(cartella):
    """Le classi del ponte e delle sue dipendenze: java diretto, senza un Maven per ogni partita."""
    f = cartella / "classpath.txt"
    subprocess.run(["mvn", "-B", "-q", "dependency:build-classpath", f"-Dmdep.outputFile={f}"],
                   cwd=RADICE / "bridge", check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return f"{RADICE}/bridge/target/classes:{f.read_text().strip()}"


def gioca(opzioni, cp, seme, mazzi):
    d = opzioni.cartella / str(seme)
    (d / "casa").mkdir(parents=True, exist_ok=True)
    (d / "mazzi.txt").write_text(";".join(mazzi))
    porta = 20000 + seme % 20000
    limite = 960 if opzioni.giocatori == 2 else 1500
    java = ["java", "-Xmx2g", f"-Duser.home={d}/casa", f"-Dfrg.registri={d}/registri", f"-Dfrg.forge.dir={RADICE}/forge",
            "-cp", cp, "frg.bridge.Ponte", "--seme", str(seme), "--porta", str(porta), "--attesa-client", "200",
            "--durata-max", str(limite), "--mazzo-umano", mazzi[0], "--mazzo-ia", ";".join(mazzi[1:]),
            "--avversari", str(len(mazzi) - 1)]
    client = [os.environ.get("GODOT", "godot"), "--headless", "--path", str(RADICE / "client"), "--", "--prova",
              "--animazioni=spente", f"--indirizzo=ws://127.0.0.1:{porta}", f"--prova-giocatori={len(mazzi)}"]
    if opzioni.caso:
        client += [f"--prova-pilota=caso:{seme}", "--priorita=completa"]
    inizio = time.time()
    with open(d / "ponte.log", "w") as lp, open(d / "client.log", "w") as lc:
        ponte = subprocess.Popen(java, cwd=RADICE / "bridge", stdout=lp, stderr=subprocess.STDOUT)
        try:
            esito = subprocess.run(client, stdout=lc, stderr=subprocess.STDOUT, timeout=limite + 60,
                                   env=dict(os.environ, HOME=str(d / "casa"))).returncode
        except subprocess.TimeoutExpired:
            esito = "tempo scaduto"
        try:
            ponte.wait(60)
        except subprocess.TimeoutExpired:
            # Il ponte non si chiude: dove sono fermi i suoi fili dice perché
            (d / "jstack.txt").write_text(subprocess.run(["jstack", str(ponte.pid)], capture_output=True, text=True).stdout)
            ponte.kill()
            esito = f"{esito}, ponte appeso"
    print(f"{seme}: {'OK' if esito == 0 else esito}, {int(time.time() - inizio)} secondi, {'; '.join(mazzi)}", flush=True)


def senza_numeri(riga):
    """Lo stesso difetto in partite diverse deve dare la stessa riga: via i numeri e i nomi fra virgolette."""
    return re.sub(r"«[^»]*»", "«…»", re.sub(r"\d+", "N", riga)).strip()[:200]


def riassunto(cartella):
    voci, confronti, concluse = collections.defaultdict(set), 0, 0
    for d in sorted((x for x in cartella.iterdir() if x.name.isdigit()), key=lambda x: int(x.name)):
        client = (d / "client.log").read_text(errors="replace") if (d / "client.log").exists() else ""
        concluse += "PROVA CLIENT" in client
        if "PROVA CLIENT" not in client:
            voci["client senza esito"].add(d.name)
        for riga in client.splitlines():
            if riga.startswith("  - ") and not SFORTUNA.search(riga):
                voci["client: " + senza_numeri(riga[4:])].add(d.name)
            elif "SCRIPT ERROR" in riga:
                voci["script: " + senza_numeri(riga)].add(d.name)
        for riga in (d / "ponte.log").read_text(errors="replace").splitlines() if (d / "ponte.log").exists() else []:
            if riga.startswith("[ponte]") and re.search("non valido|Errore|rrore segnalato", riga):
                voci["ponte: " + senza_numeri(riga)].add(d.name)
        for registro in d.glob("registri/*.txt"):
            testo = registro.read_text(errors="replace")
            confronti += sum(int(n) for n in re.findall(r"(\d+) confronti tavolo/Forge", testo)[:1])
            for riga in testo.splitlines():
                if "!! ATTENZIONE [" in riga:
                    voci["registro: " + senza_numeri(riga[riga.index("!! ATT"):])].add(d.name)
                elif re.search(r"\sERRORE\s+(?!at )\S", riga) and "MissingResource" not in riga and not riga.startswith(" "):
                    voci["registro: " + senza_numeri(riga[riga.index("ERRORE"):])].add(d.name)
    print(f"\n{concluse} partite concluse, {confronti} confronti tavolo/Forge. Da guardare ({len(voci)}):")
    for voce, semi in sorted(voci.items(), key=lambda v: -len(v[1])):
        print(f"  {len(semi):3}  {voce}   [semi {', '.join(sorted(semi, key=int)[:5])}]")


def main():
    opzioni = argomenti()
    opzioni.cartella.mkdir(parents=True, exist_ok=True)
    if not opzioni.solo_riassunto:
        cp = classpath(opzioni.cartella)
        tutti = sorted(p.stem for p in (RADICE / "forge/forge-gui/res/quest/commanderprecons").glob("*.dck"))
        coda = queue.Queue()
        for seme in range(opzioni.seme, opzioni.seme + opzioni.partite):
            # I mazzi dipendono solo dal seme: una partita si ripete da sola, senza rifare le precedenti
            mazzi = opzioni.mazzi.split(";") if opzioni.mazzi else random.Random(seme).sample(tutti, opzioni.giocatori)
            coda.put((seme, mazzi))

        def lavora():
            while True:
                try:
                    seme, mazzi = coda.get_nowait()
                except queue.Empty:
                    return
                gioca(opzioni, cp, seme, mazzi)

        fili = [threading.Thread(target=lavora) for _ in range(opzioni.insieme)]
        for f in fili:
            f.start()
        for f in fili:
            f.join()
    riassunto(opzioni.cartella)


if __name__ == "__main__":
    main()
