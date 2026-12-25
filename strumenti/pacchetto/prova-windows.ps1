# FRG_ENHANCED — prova del pacchetto su una macchina Windows vera (CI «Pacchetto», docs/PACCHETTO.md). GPL-3.0.
#
# Fa quello che farà chi riceve lo zip: lo estrae con lo strumento di Windows in una cartella con uno spazio e una
# lettera accentata nel nome (come C:\Users\Niccolò\Desktop) e apre GIOCA.exe, che avvia da solo il ponte con il
# Java del pacchetto. Le prove:
#   0. Firme: ogni .exe e .dll del pacchetto deve avere una firma digitale valida, perché Smart App Control di
#      Windows 11 blocca i programmi senza firma (la macchina della CI non ha Smart App Control acceso: la firma è
#      la condizione che si può controllare qui).
#   1. GIOCA.exe con GIOCA.pck ma senza la cartella «gioco»: deve dire che cosa manca.
#   2. Partita col pilota automatico e i mazzi semplici: deve finire, lasciare il registro in «registri» e chiudere
#      il ponte all'uscita.
#   3. Partita Commander passando dall'editor dei mazzi: seconda apertura di fila (resta ponte-avvio-precedente.log),
#      mazzi salvati nella cartella di Forge. Il gioco crede di stare su un portatile da 4 GB: a Java vanno 900 MB.
#   4. Lo stesso GIOCA.exe con la scadenza anticipata: deve dire che è scaduto e non avviare il ponte.
# La macchina della CI ha già Java e Visual C++ installati: che il pacchetto non ne abbia bisogno lo controlla
# runtime.sh (le DLL devono stare nel Java del pacchetto) e qui si controlla che parta il Java del pacchetto.
# Uso: pwsh strumenti/pacchetto/prova-windows.ps1 -Zip FRG_ENHANCED-<versione>-windows.zip
param([Parameter(Mandatory = $true)][string]$Zip)
$ErrorActionPreference = 'Stop'

$temp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { $env:TEMP }
$base = Join-Path $temp 'prova pacchetto'
$dove = Join-Path $base ('Citt' + [char]0x00E0)
Remove-Item -Recurse -Force $base -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dove | Out-Null
Expand-Archive -Path $Zip -DestinationPath $dove
$cartella = (Get-ChildItem $dove -Directory | Select-Object -First 1).FullName
$gioca = Join-Path $cartella 'GIOCA.exe'
$registri = Join-Path $cartella 'registri'
$logGodot = Join-Path $env:APPDATA 'Godot\app_userdata\FRG_ENHANCED\logs\godot.log'
Write-Host "Pacchetto estratto in: $cartella"
Get-ChildItem $cartella | ForEach-Object { Write-Host ('  ' + $_.Name) }
$errori = @()

# 0. Firme digitali di tutti i programmi e le librerie
$senzaFirma = @(Get-ChildItem $cartella -Recurse -Include *.exe, *.dll | Where-Object {
    (Get-AuthenticodeSignature $_.FullName).Status -ne 'Valid' })
foreach ($f in @($gioca, (Join-Path $cartella 'gioco\runtime\bin\javaw.exe'))) {
  $s = Get-AuthenticodeSignature $f
  Write-Host "Firma di $($f.Substring($cartella.Length + 1)): $($s.Status), $($s.SignerCertificate.Subject)"
}
if ($senzaFirma.Count -gt 0) {
  $senzaFirma | ForEach-Object { Write-Host "  senza firma valida: $($_.FullName.Substring($cartella.Length + 1))" }
  $errori += "$($senzaFirma.Count) file .exe o .dll senza firma valida: Smart App Control li bloccherebbe"
}
if (-not (Test-Path (Join-Path $cartella 'GIOCA.pck'))) { $errori += 'manca GIOCA.pck accanto a GIOCA.exe' }

function Avvia([string]$exe, [string]$argomenti, [int]$secondi, [string]$nome) {
  Remove-Item $logGodot -ErrorAction SilentlyContinue
  $out = Join-Path $temp "$nome.out.txt"
  $err = Join-Path $temp "$nome.err.txt"
  # La cartella di lavoro NON è quella del gioco: GIOCA.exe deve trovare «gioco» accanto a sé, non dove lo si apre
  $p = Start-Process -FilePath $exe -ArgumentList $argomenti -PassThru -WorkingDirectory $temp `
    -RedirectStandardOutput $out -RedirectStandardError $err
  $null = $p.Handle  # senza questo PowerShell perde il codice di uscita
  $finito = $p.WaitForExit($secondi * 1000)
  if (-not $finito) { Stop-Process -Id $p.Id -Force }
  Start-Sleep -Seconds 1
  $testo = ''
  foreach ($f in @($out, $err, $logGodot)) {
    if (Test-Path $f) { $testo += "`n" + (Get-Content $f -Raw -Encoding utf8) }
  }
  $righe = ($testo -split "`n") | Where-Object { $_ -notmatch '^\[client\] comando' }
  Write-Host "--- $nome (finito: $finito, codice: $(if ($finito) { $p.ExitCode } else { 'fermato' }))"
  $righe | Select-Object -Last 25 | ForEach-Object { Write-Host "  $_" }
  return @{ Finito = $finito; Codice = $(if ($finito) { $p.ExitCode } else { -1 }); Testo = $testo }
}

function PonteChiuso([string]$quando) {
  Start-Sleep -Seconds 3
  $rimasti = @(Get-Process javaw, java -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$cartella*" })
  if ($rimasti.Count -gt 0) {
    $script:errori += "$quando il ponte è rimasto aperto: $($rimasti | ForEach-Object { $_.Id })"
    $rimasti | Stop-Process -Force
  }
}

# 1. GIOCA.exe e GIOCA.pck senza la cartella «gioco»
$solo = Join-Path $base 'solo'
New-Item -ItemType Directory -Force $solo | Out-Null
Copy-Item $gioca $solo
Copy-Item (Join-Path $cartella 'GIOCA.pck') $solo
$r = Avvia (Join-Path $solo 'GIOCA.exe') '--headless -- --prova' 60 'solo'
if (-not $r.Finito -or $r.Codice -ne 3 -or $r.Testo -notmatch 'Manca la cartella') {
  $errori += 'GIOCA.exe senza la cartella «gioco» non ha detto che cosa manca'
}

# 2. Partita con i mazzi semplici
$r = Avvia $gioca '--headless -- --prova --prova-mazzi=semplici "--ponte-argomenti=--seme 7 --durata-max 900"' 1200 'semplici'
if (-not $r.Finito -or $r.Codice -ne 0 -or $r.Testo -notmatch 'PROVA CLIENT OK') { $errori += 'la partita con i mazzi semplici non è finita bene' }
if ($r.Testo -match 'SCRIPT ERROR|Parse Error|Informazione nascosta') { $errori += 'errori di script nella partita con i mazzi semplici' }
if ($r.Testo -notmatch '\[pacchetto\] ponte chiuso') { $errori += 'il client non ha chiuso il ponte all''uscita' }
# La schermata di caricamento legge ponte-avvio.log mentre Java lo scrive: su Windows un file aperto può essere chiuso agli altri
foreach ($tappa in 'carte', 'regole', 'mazzi', 'menu') {
  if ($r.Testo -notmatch "\[pacchetto\] avvio: $tappa dopo") { $errori += "la schermata di caricamento non ha visto la tappa «$tappa»" }
}
PonteChiuso 'dopo la partita semplice'
$avvio = Join-Path $registri 'ponte-avvio.log'
if (-not (Test-Path $avvio)) { $errori += 'manca registri\ponte-avvio.log' }
else {
  $console = Get-Content $avvio -Raw -Encoding utf8
  if ($r.Testo -notmatch '\[pacchetto\] memoria del PC [1-9]\d* MB') { $errori += 'il gioco non ha letto quanta memoria ha il PC' }
  if ($console -notmatch 'Java 17\.') { $errori += 'il ponte non è partito con il Java 17 del pacchetto' }
  # Due letture da zip: le carte e le pedine
  if ([regex]::Matches($console, '[1-9]\d* archived files').Count -lt 2) { $errori += 'Forge non ha letto carte e pedine dai due cardsfolder.zip' }
  ($console -split "`n") | Select-Object -First 8 | ForEach-Object { Write-Host "  ponte-avvio.log: $_" }
}

# 3. Partita Commander con l'editor dei mazzi (seconda apertura)
$mazzi = '"--prova-mazzi=Arm for Battle [CMR] [2020];Arcane Maelstrom [C20] [2020]"'
$r = Avvia $gioca "--headless -- --prova --prova-editor --prova-memoria=3500 $mazzi `"--ponte-argomenti=--seme 7 --durata-max 900`"" 1200 'commander'
if (-not $r.Finito -or $r.Codice -ne 0 -or $r.Testo -notmatch 'PROVA CLIENT OK') { $errori += 'la partita Commander non è finita bene' }
if ($r.Testo -notmatch 'fatto con i clic, 100 carte, salvato') { $errori += 'l''editor dei mazzi non ha salvato il mazzo nuovo' }
if ($r.Testo -match 'SCRIPT ERROR|Parse Error|Informazione nascosta') { $errori += 'errori di script nella partita Commander' }
PonteChiuso 'dopo la partita Commander'
if ((Get-Content $avvio -Raw -Encoding utf8) -notmatch 'memoria massima 900 MB') { $errori += 'su un PC da 4 GB Java non ha ricevuto il limite di 900 MB' }
if (-not (Test-Path (Join-Path $registri 'ponte-avvio-precedente.log'))) { $errori += 'la seconda apertura ha perso ponte-avvio.log della prima' }
$salvati = Join-Path $env:APPDATA 'Forge\decks\commander'
Write-Host "Mazzi salvati in ${salvati}:"
Get-ChildItem $salvati -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('  ' + $_.Name) }

$dataDaInternet = $r.Testo -match '\[pacchetto\] scadenza .* \(da internet\)'
if ($r.Testo -notmatch '\[pacchetto\] scadenza ') { $errori += 'lo zip non ha una scadenza' }

# 4. Zip scaduto da un giorno (dalla riga di comando la data del pacchetto si può solo anticipare)
$ieri = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - 86400
$r = Avvia $gioca "--headless -- --prova --prova-scadenza=$ieri" 60 'scaduto'
if (-not $r.Finito -or $r.Codice -ne 3 -or $r.Testo -notmatch 'Questa versione .+ scaduta') { $errori += 'uno zip scaduto non dice che è scaduto' }
if ($r.Testo -match '\[pacchetto\] ponte avviato') { $errori += 'uno zip scaduto ha avviato lo stesso il ponte' }
$dataDaInternet = $dataDaInternet -or ($r.Testo -match '\[pacchetto\] scadenza .* \(da internet\)')
if (-not $dataDaInternet) { $errori += 'il gioco non è mai riuscito a leggere la data da internet: un orologio sbagliato chiuderebbe fuori chi può giocare' }

# I registri delle partite: devono essere chiusi (niente «_in-corso»), con il riepilogo in cima
$finiti = @(Get-ChildItem $registri -Filter '*.txt' | Where-Object { $_.Name -notmatch '_in-corso' })
if ($finiti.Count -lt 2) { $errori += "registri delle partite chiusi: $($finiti.Count) invece di 2" }
foreach ($f in Get-ChildItem $registri) {
  Write-Host "=== registri\$($f.Name) ($($f.Length) byte)"
  if ($f.Extension -eq '.txt') {
    Get-Content $f.FullName -Encoding utf8 -TotalCount 8 | ForEach-Object { Write-Host "  $_" }
    # Le righe ERRORE della cronaca (non bloccano: servono a vedere se Windows fa qualcosa di diverso da Linux)
    Get-Content $f.FullName -Encoding utf8 | Where-Object { $_ -match '\bERRORE\b' -and $_ -notmatch 'righe di errore' } |
      Select-Object -First 10 | ForEach-Object { Write-Host "  > $_" }
  }
}

if ($errori.Count -gt 0) {
  $errori | ForEach-Object { Write-Host "ERRORE: $_" }
  exit 1
}
Write-Host 'PACCHETTO OK su Windows: si apre senza installare nulla, gioca, scrive i registri e chiude il ponte.'
