# Prove di integrazione del client con il backend vero (DFE-18).
# CANCELLA e ricrea il database di prova fratres_fe_test (mai quello di sviluppo:
# lo controlla il comando del backend), avvia l'API di prova sulla porta 8001,
# esegue test_integrazione/ e ferma l'API.
# Uso, dalla cartella del progetto:  .\scripts\integrazione.ps1

param([string]$Backend = (Join-Path $PSScriptRoot "..\..\FratresManagerBE"))

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

$cartellaBackend = (Resolve-Path $Backend).Path
# Il Python dell'ambiente e non "uv run": fermando "uv run" l'API resta accesa.
$python = Join-Path $cartellaBackend ".venv\Scripts\python.exe"
if (-not (Test-Path $python)) { throw "Ambiente del backend non trovato: $python" }

Write-Host ""
Write-Host "==> Database di prova" -ForegroundColor Cyan
Push-Location $cartellaBackend
try { $risposta = & $python -m fratres.prove_client prepara }
finally { Pop-Location }
if ($LASTEXITCODE -ne 0) { throw "Database di prova non preparato" }
# Nome utente e codice sintetici: passano alle prove e non si stampano.
$accesso = $risposta | ConvertFrom-Json

Write-Host ""
Write-Host "==> API di prova" -ForegroundColor Cyan
$cartellaLog = Join-Path (Get-Location) "build\integrazione"
New-Item -ItemType Directory -Force $cartellaLog | Out-Null
$logErrori = Join-Path $cartellaLog "api-errori.log"
$server = Start-Process $python -ArgumentList "-m", "fratres.prove_client", "avvia" `
    -WorkingDirectory $cartellaBackend -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $cartellaLog "api.log") `
    -RedirectStandardError $logErrori

# Il processo che ascolta sulla porta di prova: con il Python di un ambiente e'
# un figlio di quello avviato qui. La porta era libera, o "prepara" si fermava.
function Get-AscoltoProva {
    netstat -ano -p TCP |
        Select-String "127\.0\.0\.1:8001\s+0\.0\.0\.0:0\s+\S+\s+(\d+)" |
        ForEach-Object { [int]$_.Matches[0].Groups[1].Value }
}

$esito = 1
$ascolto = @()
try {
    $pronta = $false
    for ($i = 0; $i -lt 60 -and -not $server.HasExited; $i++) {
        try {
            $stato = Invoke-RestMethod "http://127.0.0.1:8001/api/v1/stato" -TimeoutSec 2
            if ($stato.database -eq "ok") {
                $pronta = $true
                $ascolto = @(Get-AscoltoProva)
                break
            }
        }
        catch { }
        Start-Sleep -Milliseconds 500
    }
    if (-not $pronta) {
        if (Test-Path $logErrori) { Get-Content $logErrori -Tail 20 }
        throw "L'API di prova non risponde"
    }

    Write-Host ""
    Write-Host "==> Prove di integrazione" -ForegroundColor Cyan
    $env:FRATRES_PROVA_NOME_UTENTE = $accesso.nome_utente
    $env:FRATRES_PROVA_CODICE = $accesso.codice_primo_accesso
    flutter test test_integrazione --concurrency=1 --reporter=expanded
    $esito = $LASTEXITCODE
}
finally {
    Remove-Item Env:FRATRES_PROVA_NOME_UTENTE, Env:FRATRES_PROVA_CODICE -ErrorAction SilentlyContinue
    # Si fermano il processo avviato qui e quello che ascolta per lui, anche se
    # l'API non e' mai diventata pronta.
    if (-not $server.HasExited) { $ascolto = @(Get-AscoltoProva) }
    foreach ($numero in @($ascolto) + $server.Id) {
        Stop-Process -Id $numero -Force -ErrorAction SilentlyContinue
    }
}

Write-Host ""
if ($esito -eq 0) {
    Write-Host "Le prove di integrazione sono passate." -ForegroundColor Green
}
else {
    Write-Host "PROVE DI INTEGRAZIONE FALLITE" -ForegroundColor Red
}
exit $esito
