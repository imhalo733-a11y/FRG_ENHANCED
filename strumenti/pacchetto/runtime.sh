#!/usr/bin/env bash
# FRG_ENHANCED — Java ridotto per il pacchetto Windows (docs/PACCHETTO.md). GPL-3.0.
#
# Crea CARTELLA_PACCHETTO/gioco/runtime: un Java 17 per Windows con solo i moduli che il ponte e Forge usano,
# con i programmi (java.exe, javaw.exe...) firmati presi dal JDK per Windows
# (misurati con jdeps sulle librerie del ponte, più qualche modulo di rete e di sicurezza), senza sorgenti né manuali.
# Si prepara su Linux: jlink del JDK Temurin per Linux legge i moduli (jmods) del JDK Temurin per Windows della
# STESSA versione (jlink lo pretende). I due JDK si scaricano dalle release ufficiali di Adoptium su GitHub e restano
# in CARTELLA_JDK per le volte successive.
#
# Il runtime per Windows porta con sé vcruntime140.dll, msvcp140.dll e ucrtbase.dll: chi gioca non deve installare
# né Java né «Visual C++ Redistributable». Lo script controlla che ci siano.
# Uso: strumenti/pacchetto/runtime.sh CARTELLA_PACCHETTO [CARTELLA_JDK]
set -euo pipefail

P="${1:?Uso: runtime.sh CARTELLA_PACCHETTO [CARTELLA_JDK]}"
TEMURIN="${TEMURIN:-17.0.21+9}"
JDK="${2:-$HOME/.cache/frg-temurin}"
R="$P/gioco/runtime"

# $1 = linux o windows. Scarica (se manca) e stampa la cartella del JDK.
jdk() {
  local sistema="$1" dove="$JDK/$TEMURIN-$1" nome url
  if [ ! -d "$dove/jmods" ]; then
    case "$sistema" in
      linux) nome="OpenJDK17U-jdk_x64_linux_hotspot_${TEMURIN/+/_}.tar.gz" ;;
      windows) nome="OpenJDK17U-jdk_x64_windows_hotspot_${TEMURIN/+/_}.zip" ;;
    esac
    url="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-${TEMURIN/+/%2B}/$nome"
    echo "Scarico $nome" >&2
    rm -rf "$dove" "$dove.tmp" && mkdir -p "$dove.tmp"
    curl -sSfL --retry 4 -o "$dove.tmp/$nome" "$url"
    case "$nome" in
      *.zip) (cd "$dove.tmp" && unzip -q "$nome") ;;
      *) tar xzf "$dove.tmp/$nome" -C "$dove.tmp" ;;
    esac
    mv "$dove.tmp/jdk-$TEMURIN" "$dove" && rm -rf "$dove.tmp"
  fi
  echo "$dove"
}

LINUX="$(jdk linux)"
WINDOWS="$(jdk windows)"
rm -rf "$R"

# java.se = tutti i moduli standard (jdeps ne chiede una parte: java.desktop, java.sql, java.naming, java.net.http...);
# jdk.httpserver e jdk.sctp li vogliono le librerie di rete di Forge; jdk.unsupported Guava e Netty; jdk.localedata
# con le sole lingue it ed en, per date e numeri all'italiana come sul PC di sviluppo; il resto per HTTPS e zip.
MODULI="java.se,jdk.unsupported,jdk.httpserver,jdk.sctp,jdk.crypto.ec,jdk.crypto.cryptoki,jdk.zipfs,jdk.charsets,jdk.localedata,jdk.management"
"$LINUX/bin/jlink" --module-path "$WINDOWS/jmods" --add-modules "$MODULI" --include-locales=en,it \
  --strip-debug --no-header-files --no-man-pages --compress=2 --output "$R"

grep -E '^(JAVA_VERSION|IMPLEMENTOR)=' "$R/release"
# jlink rifà java.exe, javaw.exe e gli altri programmi di bin/ prendendoli dai jmods, dove sono senza firma digitale,
# e Smart App Control di Windows 11 li blocca. Il JDK Temurin per Windows della stessa versione ha gli stessi programmi
# firmati da Eclipse Foundation: si mettono quelli (le DLL di jlink sono già firmate). prova-windows.ps1 controlla
# che nel pacchetto ogni .exe e .dll abbia una firma valida.
for f in "$R"/bin/*.exe; do
  b="$(basename "$f")"
  test -f "$WINDOWS/bin/$b" || { echo "Manca $b nel JDK Temurin per Windows"; exit 1; }
  cp "$WINDOWS/bin/$b" "$f"
done
for f in javaw.exe java.exe vcruntime140.dll vcruntime140_1.dll msvcp140.dll ucrtbase.dll; do
  test -f "$R/bin/$f" || { echo "Manca $f nel Java del pacchetto"; exit 1; }
done
# Le licenze di Java sono oltre 100 file piccoli e quasi tutti uguali: in un solo zip accanto alle altre licenze, che
# Windows apre con due clic. A Java per partire non servono. Meno file, estrazione più veloce (docs/PACCHETTO.md).
mkdir -p "$P/gioco/LICENZE"
python3 - "$R/legal" "$P/gioco/LICENZE/java-licenze.zip" <<'PY'
import os, sys, zipfile
cartella, uscita = sys.argv[1:]
with zipfile.ZipFile(uscita, "w", zipfile.ZIP_DEFLATED) as z:
    for dove, _, nomi in sorted(os.walk(cartella)):
        for nome in sorted(nomi):
            f = os.path.join(dove, nome)
            z.write(os.path.realpath(f), os.path.relpath(f, cartella))
PY
rm -r "$R/legal"
du -sh "$R"
