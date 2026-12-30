# FratresManagerFE

Client Windows del gestionale dell'associazione Fratres, scritto in Flutter. Usa l'API del
backend, che sta nel repository separato `FratresManagerBE` accanto a questo
(`..\FratresManagerBE`). L'app lavora **solo collegata al Server**: non conserva dati del gestionale
e, senza collegamento, non lascia lavorare.

## Che cosa fa

Questa è la prima fase del client: accesso, utenze, PC e registro delle modifiche. Anagrafica,
calendario, prenotazioni e giornata di raccolta arrivano con le fasi successive
([piani di lavoro](docs/piani/README.md)).

| Ruolo | Che cosa vede dopo l'accesso |
|---|---|
| Amministratore di sistema | Utenze, Registro, Dispositivi |
| Livello 1 | Utenze, Registro |
| Livello 2, Livello 3 | «Nessuna funzione disponibile in questa versione» |

- **Accesso.** Nome utente e password. Al primo accesso, nel campo password si scrive il codice
  ricevuto e poi si sceglie la password. Il token resta solo in memoria: a ogni avvio si rifà il
  login. «Esci», la «X» e Alt+F4 chiedono conferma, dicendo che cosa si perde se c'è
  qualcosa di non salvato, e chiudono la sessione anche sul Server, se il Server
  risponde; senza collegamento la «X» chiude subito.
- **Utenze.** Elenco con ricerca, creazione e modifica, disattivazione e riattivazione,
  reimpostazione della password, codice di primo accesso (si vede una volta sola e non resta
  nella cronologia degli appunti di Windows).
- **Dispositivi.** I PC che hanno fatto almeno un accesso: nome, segno «sede», revoca e
  riammissione.
- **Registro.** Chi ha cambiato che cosa e quando, con filtri per autore, tabella, operazione,
  giorni e singola riga.
- **Collegamento.** La barra in fondo dice «Collegato» o «Non collegato». Se il Server non
  risponde, una copertura blocca le schermate senza far perdere i moduli aperti.
- **Dimensione del testo.** Da 85 a 150 % con Ctrl +, Ctrl −, Ctrl 0 o con i pulsanti nella barra
  in fondo. Dopo l'accesso è una preferenza dell'utente, salvata sul Server.

## Sviluppo

### Requisiti

- Windows 10 o 11.
- Flutter 3.50.3 (Dart 3.14.3), canale stable.
- Visual Studio (basta la 2019 16.11) con il carico di lavoro «Sviluppo di applicazioni desktop
  con C++» e il Windows 10 SDK. Serve solo per compilare; l'editor può essere un altro.
- Il backend configurato secondo il suo README («Prerequisiti», «Prima configurazione»).

### Avvio

1. Nel repository del backend: schema aggiornato e API avviata (README del backend, «API» →
   «Avvio»). **Leggere prima l'avvertenza di quella sezione**: avviando l'API, le giornate
   pubblicate con data passata vengono chiuse.
2. La prima volta, sempre nel backend, creare l'amministratore di sistema (sezione
   «Amministratore di sistema»): il comando mostra nome utente e codice di primo accesso.
3. In questo repository:

```powershell
flutter run -d windows
```

In una compilazione di debug, se manca `config.json`, l'app usa `http://127.0.0.1:8000/api/v1`.

### Controlli

```powershell
.\scripts\verifica.ps1
```

Scarica le dipendenze, formatta (`dart format` riscrive i file), analizza e lancia i test.

```powershell
.\scripts\integrazione.ps1
```

Prove del client contro il backend vero. **Cancella e ricrea** il database di prova
`fratres_fe_test`, che va preparato una volta (README del backend, «Prove di integrazione del
client»); la porta 8001 deve essere libera. Un backend in un'altra cartella si indica con
`-Backend`.

Struttura del codice e convenzioni: [CLAUDE.md](CLAUDE.md).

## Configurazione di un PC

I file stanno in `%LOCALAPPDATA%\FratresManager\`, separati per ogni utente di Windows.

### `config.json` (lo scrive chi installa)

```json
{"indirizzo_api": "https://server/api/v1"}
```

- L'indirizzo deve finire con `/api/v1`.
- `http://` è accettato solo verso il PC stesso (`localhost`, `127.0.0.1`, `[::1]`); verso un
  altro computer serve `https://`.
- Nelle compilazioni release il file è obbligatorio.
- Se manca o è sbagliato, l'app mostra solo la schermata «Non si può avviare Fratres Manager»
  con il motivo e il percorso del file.

### `postazione.json` (lo scrive l'app)

Contiene l'identificativo del PC, creato al primo avvio: è quello che il Server conosce, con il
segno «sede» e l'eventuale revoca. **Non copiarlo su un altro PC, non modificarlo e non
cancellarlo**: un identificativo nuovo è, per il Server, un PC nuovo.

## Installazione su un PC

> **Limite di questa versione.** HTTPS con il certificato interno non è ancora pronto (si prepara
> con l'installazione sul Server) e l'app rifiuta `http://` verso un altro computer. Oggi quindi
> il client funziona solo sul computer su cui gira l'API.

1. Sul PC di sviluppo:

   ```powershell
   flutter build windows --release
   ```

2. Copiare sul PC **tutta** la cartella `build\windows\x64\runner\Release`: `fratres_manager.exe`,
   `flutter_windows.dll` e la cartella `data`. L'eseguibile da solo non parte.
3. Sul PC serve il **Microsoft Visual C++ Redistributable x64** (`vc_redist.x64.exe`, dal sito di
   Microsoft). Flutter e Visual Studio non servono.
4. Creare la cartella dei file e `config.json`, con l'indirizzo giusto, dall'account di Windows
   che userà il gestionale:

   ```powershell
   New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\FratresManager"
   ```

   ```powershell
   Set-Content "$env:LOCALAPPDATA\FratresManager\config.json" -Encoding ascii -Value '{"indirizzo_api": "http://127.0.0.1:8000/api/v1"}'
   ```

5. Avviare `fratres_manager.exe`.

Programma di installazione, cartella di destinazione, collegamento sul desktop e aggiornamenti
non sono ancora decisi.

## Prova a mano completa

Si fa contro il backend locale, con utenze dai nomi inventati. Gli esiti si annotano nel
[piano della fase](docs/piani/fase-1.md), non qui.

**Preparazione**: API avviata sul database di sviluppo, un amministratore di sistema con
password, app avviata. Le righe 1 e 2 e «Con un secondo PC» vogliono la compilazione release e un
`config.json` creato come ai passi 1 e 4 di «Installazione su un PC»; le altre righe vanno bene anche
con `flutter run -d windows`.

### Avvio e collegamento

| # | Passaggio | Atteso |
|---|---|---|
| 1 | Rinominare `config.json` e avviare l'eseguibile release | Schermata «Non si può avviare Fratres Manager» con il percorso del file |
| 2 | Rimettere `config.json` e riavviare | Pagina di accesso, «Collegato» in fondo |
| 3 | Fermare l'API, poi riavviarla | Entro pochi secondi la copertura con motivo, indirizzo e «Riprova ora»; al ritorno sparisce |

### Amministratore di sistema

| # | Passaggio | Atteso |
|---|---|---|
| 4 | Accedere | Si apre Utenze; menu Utenze, Registro, Dispositivi |
| 5 | «Nuova utenza» tre volte: un Livello 1, un Livello 2, un Livello 3 | Nessun campo rosso prima di «Crea utenza»; il nome utente lo sceglie il Server; viene offerto il codice. Annotare i codici per le righe 11 e 16 |
| 6 | Generare il codice e premere «Copia», poi «Ho consegnato il codice» | La finestra non si chiude con Esc; dopo «Copia» Ctrl+V incolla e Win+V non mostra il codice; a finestra chiusa Ctrl+V non incolla più |
| 7 | Utenze: «Cerca», «Mostra le disattivate», Tab su una riga e Invio, la propria utenza | Filtri corretti; sulla propria utenza si può solo modificare nome e cognome |
| 8 | Dispositivi: aprire il PC in uso, rinominarlo, mettergli e togliergli «sede» | «(questo PC)» con «Revoca» spenta; conferme con le conseguenze scritte |
| 9 | «Modifiche nel registro» dalla finestra del PC | Registro filtrato su quella riga |
| 10 | Registro: filtri per autore, tabella, operazione e giorni; «Azzera»; «Carica precedenti» (compare con più di 50 voci); aprire una voce e «Modifiche di questa riga» | Elenco coerente con i filtri; nel dettaglio campo, prima e dopo |

### Livello 1

| # | Passaggio | Atteso |
|---|---|---|
| 11 | Primo accesso con il codice: password diverse, password debole, poi una buona | Messaggi sotto i campi; dopo «Salva la password e accedi» si entra senza rifare il login |
| 12 | Menu | Solo Utenze e Registro |
| 13 | Aprire l'utenza dell'amministratore di sistema | Nessuna azione: «Riservata all'amministratore di sistema.» |
| 14 | Sull'utenza di Livello 3: «Modifica», «Disattiva», «Riattiva», «Reimposta password»; alla fine generare un codice nuovo, da usare alla riga 16 | Conferme con le conseguenze scritte; stato aggiornato nell'elenco |
| 15 | Registro e «Modifiche nel registro» da un'utenza | Come per l'amministratore |

### Livello 2 e Livello 3

| # | Passaggio | Atteso |
|---|---|---|
| 16 | Primo accesso di ciascuno | «Nessuna funzione disponibile in questa versione», con nome, ruolo ed «Esci»; nessun menu |

### Per tutti

| # | Passaggio | Atteso |
|---|---|---|
| 17 | Password sbagliata; «Mostra password» | Messaggio, nome rimasto, password svuotata con il cursore dentro |
| 18 | Ripetere l'errore fino al blocco (su un'utenza di prova) | Messaggio di utenza bloccata; nell'elenco «Bloccata fino alle …» |
| 19 | Ctrl +, Ctrl −, Ctrl 0 e A−/A+, anche sotto la copertura | Il testo cambia; a 150 % niente di tagliato su nessuna pagina |
| 20 | Cambiare la dimensione, «Esci», rientrare; poi entrare con un altro utente | Ognuno ritrova la sua; alla pagina di accesso è 100 % |
| 21 | Chiudere con la «X», rispondere «Chiudi» e riaprire | Si rifà l'accesso; nel registro c'è l'uscita |
| 22 | «X» con un salvataggio in corso; revoca di un PC con lavoro non ancora inviato | Passaggi nelle righe P7, P9 e P10 delle prove a mano del piano della fase |

### Con un secondo PC

Sullo stesso computer un secondo PC si simula con una cartella dati diversa (serve la
compilazione release e `config.json` al suo posto):

```powershell
$dati = $env:LOCALAPPDATA
$env:LOCALAPPDATA = "$env:TEMP\fratres-pc2"
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\FratresManager" | Out-Null
Copy-Item "$dati\FratresManager\config.json" "$env:LOCALAPPDATA\FratresManager\"
Start-Process .\build\windows\x64\runner\Release\fratres_manager.exe
$env:LOCALAPPDATA = $dati
```

| # | Passaggio | Atteso |
|---|---|---|
| 23 | Entrare dal secondo PC; dal primo, come amministratore di sistema, «Aggiorna» in Dispositivi e revocarlo; poi nel secondo fare un'azione, per esempio «Aggiorna» | Il secondo torna all'accesso e non rientra |
| 24 | Riammetterlo | Rientra, senza «sede» |
| 25 | Modificare lo stesso campo di un'utenza dai due PC, senza «Aggiorna» nel secondo | Il secondo è avvisato e rilegge; nel registro c'è un «Conflitto» |

## Documenti

- [Piani di lavoro e decisioni](docs/piani/README.md)
- Requisiti funzionali: https://claude.ai/artifact/2iVMeazrBuSSQfT815zWEJ
- Specifiche tecniche: https://claude.ai/artifact/4dwERnRNHBTqdkq8gVDYwn
- Contratto dell'API: sezione «API» del README del backend
