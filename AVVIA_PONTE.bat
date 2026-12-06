@echo off
rem ---------------------------------------------------------------------------
rem FRG_ENHANCED - avvia il ponte su Windows (Fase 3).
rem Doppio clic: cerca Java e Maven, compila Forge la prima volta, avvia il ponte.
rem Poi apri il client in Godot (client\project.godot) e premi Esegui (F5).
rem Piu' comodo: GIOCA.bat aggiorna il progetto e apre ponte e client insieme.
rem Opzioni del ponte, per esempio:  AVVIA_PONTE.bat --veloce
rem ---------------------------------------------------------------------------
setlocal EnableDelayedExpansion
cd /d "%~dp0"
title FRG_ENHANCED - ponte

if not exist "forge\forge-gui\res" (
  echo [ERRORE] La cartella forge e' vuota. Il repository va clonato con i submodule:
  echo   git clone --recurse-submodules --shallow-submodules https://github.com/imhalo733-a11y/FRG_ENHANCED.git
  goto :fine_errore
)

rem --- 1. Java 17 o superiore (JDK) -------------------------------------------
if defined JAVA_HOME if exist "%JAVA_HOME%\bin\javac.exe" goto :java_trovato
set "JAVA_HOME="
for /d %%d in ("%USERPROFILE%\.jdks\*") do (
  if not defined JAVA_HOME if exist "%%d\bin\javac.exe" set "JAVA_HOME=%%d"
)
if not defined JAVA_HOME for /d %%d in ("%ProgramFiles%\Eclipse Adoptium\jdk-*" "%ProgramFiles%\BellSoft\*" "%ProgramFiles%\Java\jdk-*") do (
  if not defined JAVA_HOME if exist "%%d\bin\javac.exe" set "JAVA_HOME=%%d"
)
if not defined JAVA_HOME (
  echo [ERRORE] Non trovo un JDK 17 o superiore. Installane uno, per esempio Eclipse Temurin 17.
  goto :fine_errore
)
:java_trovato
echo Java: %JAVA_HOME%

rem --- 2. Maven: quello incluso in IntelliJ IDEA, uno installato, oppure ------
rem        il Maven Wrapper del repository (mvnw.cmd), che lo scarica da solo.
set "MVN="
for /d %%d in ("%ProgramFiles%\JetBrains\*" "%LOCALAPPDATA%\Programs\*IntelliJ*" "%LOCALAPPDATA%\JetBrains\Toolbox\apps\*") do (
  if not defined MVN if exist "%%d\plugins\maven\lib\maven3\bin\mvn.cmd" set "MVN=%%d\plugins\maven\lib\maven3\bin\mvn.cmd"
)
if not defined MVN for /f "delims=" %%m in ('where mvn.cmd 2^>nul') do if not defined MVN set "MVN=%%m"
if not defined MVN (
  set "MVN=%~dp0mvnw.cmd"
  echo Maven non trovato sul PC: uso il Maven Wrapper del progetto.
  echo La prima volta scarica Maven, circa 10 MB.
)
echo Maven: %MVN%

rem --- 3. Forge: si compila solo quando cambia il commit del submodule ---------
set "FORGE_COMMIT=sconosciuto"
for /f %%c in ('git -C forge rev-parse HEAD 2^>nul') do set "FORGE_COMMIT=%%c"
if not exist "bridge\target" mkdir "bridge\target"
if not exist "bridge\target\forge-!FORGE_COMMIT!.ok" (
  echo.
  echo Compilo i moduli di Forge: la prima volta ci vogliono alcuni minuti...
  pushd forge
  call "%MVN%" -B -q -pl forge-gui -am flatten:flatten install -DskipTests
  if errorlevel 1 (
    popd
    echo [ERRORE] Compilazione di Forge non riuscita.
    goto :fine_errore
  )
  popd
  type nul > "bridge\target\forge-!FORGE_COMMIT!.ok"
)

rem --- 4. Ponte ---------------------------------------------------------------
echo.
echo Avvio del ponte. Quando dice "In ascolto", apri il client in Godot e premi F5.
echo Per chiudere: chiudi questa finestra.
echo.
pushd bridge
call "%MVN%" -B -q compile exec:java "-Dexec.args=%*"
popd
echo.
echo Il ponte si e' chiuso.
rem GIOCA.bat imposta FRG_SENZA_PAUSA: la finestra del ponte si chiude da sola
if not defined FRG_SENZA_PAUSA pause
exit /b 0

:fine_errore
echo.
pause
exit /b 1
