@echo off
rem ---------------------------------------------------------------------------
rem FRG_ENHANCED - gioca con un doppio clic.
rem 1. aggiorna il progetto da GitHub (git pull);
rem 2. apre il ponte in una finestra sua (AVVIA_PONTE.bat);
rem 3. prepara e apre il client Godot, che aspetta da solo il ponte.
rem Opzioni del ponte, per esempio:  GIOCA.bat --spettatore --veloce
rem Godot: cercato accanto alla cartella del progetto (C:\ForgeSviluppo), sul Desktop,
rem in Download, oppure nella variabile GODOT con il percorso completo dell'eseguibile.
rem
rem Tutto il lavoro sta in un solo blocco tra parentesi: Windows lo legge per intero prima
rem di eseguirlo, quindi l'aggiornamento puo' cambiare anche questo file senza confonderlo.
rem Nel blocco: niente goto, variabili con i punti esclamativi, nessuna parentesi nei testi.
rem ---------------------------------------------------------------------------
setlocal EnableDelayedExpansion
cd /d "%~dp0"
title FRG_ENHANCED - avvio

(
  echo Aggiorno il progetto da GitHub...
  git pull --ff-only
  if errorlevel 1 (
    echo.
    echo [ATTENZIONE] Aggiornamento non riuscito: gioco con la versione gia' presente sul PC.
    echo Se succede ogni volta, copia le righe qui sopra e mandale a Claude.
    echo.
    timeout /t 10
  ) else (
    git submodule update --init --depth 1
  )

  set "GODOT_EXE="
  if defined GODOT if exist "!GODOT!" set "GODOT_EXE=!GODOT!"
  if not defined GODOT_EXE for %%g in ("%~dp0..\Godot_v4*_win64.exe" "%USERPROFILE%\Desktop\Godot_v4*_win64.exe" "%USERPROFILE%\Downloads\Godot_v4*_win64.exe") do (
    if not defined GODOT_EXE if exist "%%~g" set "GODOT_EXE=%%~g"
  )
  if not defined GODOT_EXE for /f "delims=" %%g in ('where godot 2^>nul') do if not defined GODOT_EXE set "GODOT_EXE=%%g"
  if not defined GODOT_EXE (
    echo.
    echo [ERRORE] Non trovo Godot. Metti Godot_v4.7.1-stable_win64.exe in C:\ForgeSviluppo,
    echo accanto alla cartella FRG_ENHANCED, e riprova.
    echo.
    pause
    exit /b 1
  )
  echo Godot: !GODOT_EXE!

  set "FRG_SENZA_PAUSA=1"
  start "FRG_ENHANCED - ponte" cmd /c ""%~dp0AVVIA_PONTE.bat" %*"

  echo.
  echo Preparo il client...
  "!GODOT_EXE!" --headless --path "%~dp0client" --import >nul 2>&1
  rem A volte la prima importazione di Godot si interrompe: in quel caso si ripete una volta.
  if !errorlevel! neq 0 "!GODOT_EXE!" --headless --path "%~dp0client" --import >nul 2>&1
  echo Apro il client. Se il ponte sta ancora compilando, il client aspetta da solo.
  start "" "!GODOT_EXE!" --path "%~dp0client"
  timeout /t 3 >nul
  exit /b 0
)
