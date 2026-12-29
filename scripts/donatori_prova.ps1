# Donatori inventati per le prove a mano, nel database di sviluppo fratres_dev.
# Aggiunge le schede di donatori_prova.py che mancano (riconosciute dal codice
# fiscale): non cancella niente e non annulla le modifiche a quelle che ci sono.
# Servono un amministratore attivo e un PC gia' usato per accedere.
# Uso, dalla cartella del progetto:  .\scripts\donatori_prova.ps1

param([string]$Backend = (Join-Path $PSScriptRoot "..\..\FratresManagerBE"))

$ErrorActionPreference = "Stop"

$cartellaBackend = (Resolve-Path $Backend).Path
$python = Join-Path $cartellaBackend ".venv\Scripts\python.exe"
if (-not (Test-Path $python)) { throw "Ambiente del backend non trovato: $python" }

# Dalla cartella del backend, dove sta il suo .env.
Push-Location $cartellaBackend
try { & $python -B -X utf8 (Join-Path $PSScriptRoot "donatori_prova.py") }
finally { Pop-Location }
exit $LASTEXITCODE
