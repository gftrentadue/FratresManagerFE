# Esegue tutti i controlli del progetto, in sequenza.
# Si ferma al primo controllo che fallisce.
# "dart format" riscrive i file non formattati e li elenca: vanno nello stesso commit.
# Uso, dalla cartella del progetto:  .\scripts\verifica.ps1

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

function Esegui {
    param([string]$Titolo, [string[]]$Comando)
    Write-Host ""
    Write-Host "==> $Titolo" -ForegroundColor Cyan
    & $Comando[0] $Comando[1..($Comando.Length - 1)]
    if ($LASTEXITCODE -ne 0) {
        Write-Host ""
        Write-Host "VERIFICA FALLITA: $Titolo" -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

Esegui "Dipendenze" @("flutter", "pub", "get")
Esegui "Formattazione" @("dart", "format", ".")
Esegui "Analisi: errori e stile" @("flutter", "analyze")
Esegui "Test" @("flutter", "test")

Write-Host ""
Write-Host "Tutti i controlli sono passati." -ForegroundColor Green
