# Fase FE-1 – Fondamenta, accesso, utenze, dispositivi, registro

Branch: `feature/fase_fe_1` (da `develop`) · Specifiche: 3 (Vincoli), 7.2, 7.3, 7.5 (online;
solo predisposizione per il lavoro senza rete), 7.7, 7.8 · Requisiti: RF-20, RF-21 (scala del
testo), RNF-07, RNF-15, RNF-10 (la parte di giornata è in FE-4) ·
Backend: fase 2 conclusa (README, sezioni «Indirizzi», «Autenticazione», «Scritture», «Registro»,
«Errori»)

## Stato attuale
- Passo corrente: P1 – Decisioni di avvio (**In preparazione**: piano scritto il 04/12/2026, nessun
  codice, nessun progetto Flutter ancora creato; il repository contiene solo `CLAUDE.md` e
  `docs/`).
- Prossima azione: l'utente legge il piano e risponde alle Proposte DFE-1 … DFE-17; poi, con il
  suo via libera, Claude crea il progetto (P2) e l'utente lo prova e lo committa.
- In attesa dell'utente: approvazione del piano. Punti da guardare per primi: **DFE-7** (il token
  resta tra un riavvio e l'altro?), **DFE-14** (la scala del testo scelta dall'utente non ha
  un indirizzo che la salvi fino alla fase 7 del backend: vedi Richieste al backend), **DFE-2**
  (nome e organizzazione del pacchetto, che non si cambiano più) e **DFE-8** (i PC della sede
  hanno più account Windows?).

## Obiettivo e confini
Alla fine della fase il client Windows: si collega all'API indicata da un file di configurazione;
mostra sempre se è collegato al Server e, se non lo è, non lascia lavorare; permette login, primo
accesso e uscita; applica la scala del testo (85–150 %) e l'uso da tastiera; mostra le funzioni
permesse al ruolo; offre a LIVELLO_1 e AMMINISTRATORE_SISTEMA la gestione delle utenze e la
consultazione del registro, e all'AMMINISTRATORE_SISTEMA la gestione dei dispositivi. Ha già lo
strato di accesso ai dati e di scrittura su cui poggeranno le fasi successive, senza
copia locale.

Il perimetro viene dalla Specifiche, non da una scelta nostra: la **prima versione lavora solo
online** (Specifiche 3 «Vincoli» e 7.5 «Prima versione»: «in seguito» il lavoro senza rete), il client è **Windows desktop** (l'app
Android è RNF-06, in seguito) e le Specifiche chiamano «predisposizione» solo ciò che serve a
non rifare il lavoro dopo.

**LIVELLO_3 dopo l'accesso non ha funzioni in questa fase**: le sue aree (elenco da
contattare ed esiti, tendina e prenotazione in sede) sono in FE-3 e i messaggi di conferma in
FE-6; nessun indirizzo di anagrafica gli è aperto (README del backend, matrice dei permessi dei
Requisiti). Il client mostra una pagina che lo dice (DFE-17).

Fuori da questa fase:

| Cosa | Fase | Perché |
|---|---|---|
| Anagrafica, ricerca, scheda | FE-2 | Il contratto c'è (backend fase 3), ma è un blocco a sé |
| Calendario, prenotazioni, contatti, elenco, avvisi | FE-3 | Aspetta P14 del backend (codici d'errore della fase 4 non ancora nel README) |
| Giornata in tempo reale (WebSocket/SSE) | FE-4 | Il canale non esiste ancora |
| Copia locale SQLite, coda delle operazioni, `GET /modifiche`, calcolo di idoneità in Dart | FE-5 | 7.5 «in seguito»; il client online legge `idoneo_oggi` e `ferma_oggi` dall'API |
| Chiavi UUID generate dalla postazione (5.1) | FE-5 | Oggi l'API assegna `id` e matricola (il corpo di `POST /donatori` non accetta `id`) |
| App Android, accesso da fuori sede, RF-27, HTTPS con certificato interno | In seguito | Requisiti e Specifiche |

## Punti del contratto da tenere presenti
Letti nel README e nel codice del backend il 04/12/2026; se il backend cambia, il README vince.
- **Intestazioni.** `X-Dispositivo` (UUID dell'installazione, uguale a quello del login) in ogni
  richiesta; `Authorization: Bearer <token>` dopo il login; `X-Operazione` (UUID nuovo) in ogni
  scrittura **tranne** login, primo accesso, uscita e richiesta del codice di primo accesso.
- **Scritture.** Corpo con `ora_modifica` (con fuso) e, per le modifiche, `versione`; campi non
  previsti rifiutati (422). Risposta `{id, versione}`, a volte con `avviso` (riuscita, da mostrare
  come informazione). Dopo un errore di rete si rinvia con lo **stesso** `X-Operazione`.
- **Token.** Non scade; smette di valere con l'uscita, la disattivazione, la reimpostazione della
  password o la revoca del PC. Un 401 `NON_AUTENTICATO` riporta al login.
- **Primo accesso.** `POST /accesso` con il codice nel campo `password` risponde 409
  `PRIMO_ACCESSO_RICHIESTO`; poi `POST /accesso/primo`.
- **Date.** Con fuso. Dart non scrive l'offset in `toIso8601String()` per un `DateTime` locale: si
  scrive un formattatore proprio (P5).
- **Registro.** 50 voci per volta, pagina successiva con `prima_di`; nell'indirizzo il «+» di un
  fuso si scrive `%2B`; un parametro sconosciuto è rifiutato.
- **Scala del testo.** Il login restituisce `utente.scala_testo`; nessun indirizzo la scrive. Non è
  una dimenticanza: RF-21 (dimensione del testo) è assegnato alla fase 7 del backend (D3-1, D3-4).
  Vedi DFE-14 e Richieste al backend.
- **Ruoli.** L1, L2, L3 e AMMINISTRATORE_SISTEMA dal campo `utente.ruolo`; l'AMM può tutto ciò che
  può L1, e le utenze AMM sono riservate all'AMM (D2-27).

## Decisioni
Scelte che le Specifiche non fissano; vanno confermate prima del codice che ne dipende. «Alt.» è
l'alternativa scartata. Vincolo comune a tutte: Claude non può lanciare `dart run` (quindi
`build_runner`), `flutter run` né `git` (README dei piani, «Chi esegue cosa»).

| # | Domanda | Proposta | Stato | Rif. |
|---|---|---|---|---|
| DFE-1 | Che cosa c'è in FE-1 e che cosa no? | Come nella tabella «Fuori da questa fase»: Windows desktop, solo online, con le predisposizioni di DFE-10. Alt.: includere subito la piattaforma Android nel progetto (costa poco ora, ma il client non si prova su Android prima di RNF-06) | Proposta | 3, 7.5, RNF-06 |
| DFE-2 | Nome del progetto Flutter e organizzazione | `flutter create --project-name fratres_manager --org it.fratres --platforms=windows .` (nome del pacchetto Dart e identificativo dell'app non si cambiano senza fatica). Alt.: `fratres_manager_fe`, altra `--org` (l'utente indica il dominio che preferisce) | Proposta | — |
| DFE-3 | Gestione dello stato | `flutter_riverpod` (senza il generatore `riverpod_generator`), provider scritti a mano. Alt.: `bloc`, `provider` | Proposta | — |
| DFE-4 | Navigazione | `go_router`, con `redirect` per login e ruolo. Alt.: `Navigator` a mano, `auto_route` (richiede generazione) | Proposta | 7.7 |
| DFE-5 | Client HTTP | `dio`, con intercettori per intestazioni ed errori, in un livello sottile scritto a mano. Alt.: pacchetto `http`; client generato dal documento OpenAPI di `/api/v1/docs` (scartato: richiede un generatore che Claude non può lanciare, e rende i tipi opachi) | Proposta | 7.2 |
| DFE-6 | Modelli e serializzazione | Classi Dart 3 immutabili scritte a mano con `fromJson`/`toJson`; nessun `freezed`, `json_serializable`, `build_runner`. Alt.: `freezed` (meno codice, ma ogni modifica ai modelli richiede che l'utente lanci `dart run build_runner`) | Proposta | vincolo |
| DFE-7 | Il token resta tra un riavvio e l'altro? Il token non scade e dà accesso a dati sanitari; le postazioni di sede sono condivise tra volontari; le Specifiche escludono il blocco per inattività (RNF-15), non dicono nulla sul riavvio | **Token solo in memoria**: a ogni avvio dell'app si rifà il login. Niente archivio protetto, una dipendenza in meno. Alt.: token in `flutter_secure_storage` (Credential Manager di Windows), l'app si riapre già collegata | **In attesa dell'utente** | RNF-15, 7.8 |
| DFE-8 | Configurazione e dati della postazione | Due file JSON in `%LOCALAPPDATA%\FratresManager\` (per utente di Windows ma **non** nel profilo che si sposta con l'utente da un PC all'altro): `config.json` (indirizzo dell'API; in sviluppo se manca vale `http://127.0.0.1:8000/api/v1`; lo scrive chi installa) e `postazione.json` (UUID del dispositivo generato al primo avvio e conservato, ultima scala del testo, nome del computer). L'UUID identifica il **PC**, che l'amministratore registra come «sede» e può revocare (D2-3, D2-12): un profilo itinerante lo porterebbe su un'altra macchina. Domanda per l'utente: se i PC della sede hanno più account Windows, lo stesso PC comparirebbe con più UUID (uno per account) e andrebbe registrato più volte; in quel caso si usa `%PROGRAMDATA%\FratresManager\` (valido per tutto il PC, ma il secondo account non può modificare il file scritto dal primo, quindi l'ultima scala del testo andrebbe in un terzo file per utente). Alt.: file accanto all'eseguibile; `--dart-define` (richiede una compilazione per installazione, contro «file di configurazione» di 7.2) | Proposta | 7.2, D-309, D2-3 |
| DFE-9 | Struttura delle cartelle | Per funzione: `lib/core/` (configurazione, API, errori, tema, scala, connessione), `lib/features/<area>/` (accesso, utenze, dispositivi, registro) ognuna con `dati/` (repository), `dominio/` (modelli), `interfaccia/` (schermate); nomi in italiano come le Specifiche (`donatore`, `giornata`, `prenotazione`). Alt.: per livelli (`models/`, `services/`, `screens/`) | Proposta | convenzioni BE |
| DFE-10 | Che cosa si predispone ora per il lavoro senza rete? | Solo due punti di appoggio: (a) ogni funzione legge e scrive tramite un'interfaccia `Repository` oggi realizzata dall'API; (b) tutte le scritture passano da un unico `ServizioScrittura` che crea `X-Operazione` e `ora_modifica`, e ripete la richiesta con lo **stesso** UUID dopo un errore di rete o un timeout, senza coda salvata. Nessun SQLite, nessun `GET /modifiche`. Alt.: niente predisposizione (più semplice, ma la fase FE-5 toccherebbe ogni schermata) | Proposta | 7.5, D2-4 |
| DFE-11 | Come si prova il client? | `flutter test`: prove su modelli, livello API (con un server finto scritto a mano come adattatore di `dio`, senza pacchetti in più) e schermate (widget test). Prova della scala: ogni schermata si apre a 150 % (`TextScaler.linear(1.5)`, finestra 1280×720) e il test fallisce se c'è un overflow. In più una **prova a mano** per fase, contro il backend locale con i dati di sviluppo, scritta nel passo di chiusura. Alt.: `integration_test` automatico contro il backend (richiede database e API avviati dal test: oltre FE-1) | Proposta | RF-21, RNF-10 |
| DFE-12 | Quale verifica completa? | `scripts\verifica.ps1` del client, scritto ed eseguito da Claude (può lanciarlo anche l'utente): `flutter pub get`, `dart format .` (riscrive i file e ne elenca i cambiati, che vanno nello stesso commit), `flutter analyze`, `flutter test`. Regole di analisi: `flutter_lints` più `strict-casts`, `strict-inference`, `strict-raw-types`. Alt.: la verifica controlla soltanto la formattazione (`dart format --set-exit-if-changed .`, come `ruff format --check` del backend) e Claude formatta prima di lanciarla | Proposta | CLAUDE.md BE |
| DFE-13 | Branch e primo commit | Come il backend: `master` (versioni rilasciate), `develop`, `feature/…`. Il repository è vuoto: l'utente fa il primo commit con questo piano su `master`, crea `develop` e da lì `feature/fase_fe_1`. Alt.: lavorare solo su `develop` finché non c'è una versione da rilasciare | Proposta | CLAUDE.md BE |
| DFE-14 | Come si cambia la scala del testo? Le Specifiche (3, «Vincoli») vogliono la preferenza in `utente.scala_testo` e, prima del login, l'ultimo valore della postazione; il login la restituisce, ma nessun indirizzo la scrive perché RF-21 è assegnato alla fase 7 del backend (D3-1, D3-4) | In FE-1 la scala si legge dal login e si cambia in locale (Ctrl +, Ctrl −, Ctrl 0 e un selettore), salvando l'ultimo valore in `postazione.json`; il salvataggio in `utente.scala_testo` aspetta l'indirizzo che il backend ha in programma per la fase 7: **Richiesta al backend R-1**, la scelta dell'utente è se anticiparlo. Livelli 85, 100, 115, 130, 150 %. Alt.: rimandare tutta la scala a FE-6 | **In attesa dell'utente** | RF-21, 3, 5.7 |
| DFE-15 | Lingua, date e numeri | Solo italiano (`flutter_localizations`, `intl`), date `gg/mm/aaaa` e ore a 24 ore nell'interfaccia; all'API date ISO 8601 con offset scritte da un formattatore proprio (vedi «Date»); fuso del PC | Proposta | 7.2 |
| DFE-16 | Come si rileva il collegamento? | Indicatore sempre visibile (collegato / non collegato, non la qualità) basato su `GET /stato` ogni 5 secondi, come il ripiego del tempo reale delle Specifiche; due tentativi consecutivi falliti = «non collegato» e una copertura che blocca le schermate finché il Server non risponde; al ritorno si riprende dove si era. Alt.: dedurlo solo dalle richieste fallite (non si accorge di una caduta mentre l'utente non fa nulla) | Proposta | 3, 7.2, 7.5 |
| DFE-17 | Tema, componenti e che cosa vede LIVELLO_3 | Material 3 con tema denso da desktop, `NavigationRail` laterale, voci di menu dal ruolo (L1/AMM: utenze, registro; AMM: dispositivi), nessuna libreria di componenti in più. L3 vede dopo l'accesso una pagina «Nessuna funzione disponibile in questa versione» finché non c'è FE-3. Alt.: `fluent_ui` (aspetto Windows, ma non riusabile su Android) | Proposta | 7.7, RNF-06 |

## Passi

### P1 – Decisioni di avvio
- Stato: In corso (piano scritto il 04/12/2026, in attesa delle risposte dell'utente)
- Specifiche: 3, 7.2, 7.5, 7.7, 7.8
- Cosa: l'utente conferma o corregge DFE-1 … DFE-17 una per una; le confermate passano a
  «Confermata (data)».
- File: questo piano.
- Fatto quando: nessuna riga «Proposta» in tabella tra quelle che il passo successivo richiede
  (DFE-1, DFE-2, DFE-3 … DFE-6, DFE-8, DFE-13).
- Note per riprendere: —

### P2 – Creazione del progetto
- Stato: Da fare
- Specifiche: 7.2
- Cosa: dopo le conferme di P1 e il via libera dell'utente, Claude lancia il comando di DFE-2 da
  una chat aperta nella cartella del repository:
  ```powershell
  flutter create --project-name fratres_manager --org it.fratres --platforms=windows .
  ```
  Poi toglie il widget test di esempio e il codice dimostrativo di `lib/main.dart`; gli altri
  file di progetto si scrivono solo dopo aver letto la struttura generata (`pubspec.yaml`,
  `analysis_options.yaml`, `windows/`). L'utente prova l'avvio e fa il commit.
- File: tutto ciò che `flutter create` genera.
- Fatto quando: `flutter analyze`, eseguito da Claude, passa e l'utente riporta che
  `flutter run -d windows` apre la finestra dell'app.
- Note per riprendere: —

### P3 – Pacchetti, regole, `CLAUDE.md` e script di verifica
- Stato: Da fare
- Specifiche: —
- Cosa: pacchetti di DFE-3 … DFE-5, DFE-15 e `flutter_lints` in `pubspec.yaml` (aggiunti con
  `flutter pub add`); `analysis_options.yaml` (DFE-12); `scripts\verifica.ps1`; completamento del
  `CLAUDE.md` del client (creato il 14/12/2026 con le regole di lavoro) con la struttura e i
  comandi del progetto; struttura di cartelle di DFE-9 con un file per cartella.
- File: `pubspec.yaml`, `analysis_options.yaml`, `scripts/verifica.ps1`, `CLAUDE.md`, `lib/`.
- Fatto quando: `.\scripts\verifica.ps1`, eseguita da Claude, passa sul progetto ancora vuoto.
- Note per riprendere: —

### P4 – Configurazione e dati della postazione
- Stato: Da fare
- Specifiche: 7.2, 7.5; D2-3, D2-13 del backend
- Cosa: lettura di `config.json` (errore chiaro e in italiano se manca l'indirizzo in produzione
  o se è malformato), generazione e conservazione dell'UUID del dispositivo, nome del computer,
  ultima scala del testo (DFE-8).
- File: `lib/core/configurazione/`, `test/core/configurazione/`.
- Fatto quando: test su file assente, malformato, indirizzo senza `/api/v1`, UUID generato una
  volta sola e riletto uguale; gli archivi si provano su una cartella temporanea, mai su
  `%LOCALAPPDATA%` dell'utente.
- Note per riprendere: —

### P5 – Livello API, errori e scritture
- Stato: Da fare
- Specifiche: 7.3, 7.5; README del backend («Autenticazione», «Scritture», «Errori»)
- Cosa: client `dio` con `X-Dispositivo` e `Authorization`; busta degli errori
  (`{errore: {codice, messaggio, dettagli}}`) trasformata in un tipo `ErroreApi` con codice,
  messaggio da mostrare e dettagli; `avviso` delle risposte; `ServizioScrittura` (DFE-10:
  `X-Operazione`, `ora_modifica` con fuso, `versione`, ripetizione con lo stesso UUID dopo
  timeout o rete caduta); formattatore delle date con offset; 401 `NON_AUTENTICATO` che avvisa il
  resto dell'app; interfaccia `Repository` di base.
- File: `lib/core/api/`, `test/core/api/` (con il server finto di DFE-11).
- Fatto quando: test su: intestazioni giuste e assenti dove non servono (login, primo accesso,
  uscita, codice di primo accesso); errore con e senza dettagli; risposta con `avviso`; due
  invii dopo un timeout con lo stesso `X-Operazione`; UUID nuovo per un'operazione nuova; offset
  nella data (anche per un `DateTime` locale); 401; 503 e rete assente distinti.
- Note per riprendere: —

### P6 – Indicatore di connessione e blocco
- Stato: Da fare
- Specifiche: 3, 7.5
- Cosa: servizio che interroga `GET /stato` (DFE-16), indicatore sempre visibile, copertura che
  blocca le schermate quando non è collegato e le sblocca al ritorno.
- File: `lib/core/connessione/`, `test/core/connessione/`.
- Fatto quando: test con orologio finto su: collegato, un solo tentativo fallito (ancora
  collegato), due falliti (non collegato), ritorno; la copertura si vede a 150 %.
- Note per riprendere: —

### P7 – Accesso: login, primo accesso, uscita
- Stato: Da fare
- Specifiche: 7.8, RNF-15; README del backend («Autenticazione»)
- Cosa: schermata di login; flusso del primo accesso (409 `PRIMO_ACCESSO_RICHIESTO` apre la
  schermata del codice e della nuova password, con `PASSWORD_DIVERSE` e `PASSWORD_NON_VALIDA`
  mostrati dove servono); uscita; messaggi per 423 `UTENZA_BLOCCATA`, 403 `DISPOSITIVO_REVOCATO`,
  403 `UTENZA_DISATTIVATA`, 401 `CREDENZIALI_NON_VALIDE`; sessione secondo DFE-7; protezione
  delle schermate dal `redirect` del router. Nessuna password o codice in `print` o log.
- File: `lib/features/accesso/`, `test/features/accesso/`.
- Fatto quando: test su ogni esito elencato sopra; la password non compare in nessun testo di
  errore; dopo l'uscita nessuna schermata protetta è raggiungibile; **prova a mano** contro il
  backend locale con un'utenza sintetica creata dal comando di amministrazione (l'utente
  descrive l'esito).
- Note per riprendere: —

### P8 – Guscio dell'app, ruoli, scala del testo e tastiera
- Stato: Da fare
- Specifiche: RF-21, 7.7, RNF-10
- Cosa: `MaterialApp.router`, tema (DFE-17), `NavigationRail` con le voci dal ruolo, pagina di
  LIVELLO_3 senza funzioni; `TextScaler` impostato con `MediaQuery` alla radice, livelli 85–150 %,
  Ctrl +, Ctrl −, Ctrl 0 e selettore (DFE-14); scorciatoie e ordine di tabulazione delle
  schermate esistenti.
- File: `lib/core/tema/`, `lib/core/scala/`, `lib/app.dart`, `test/`.
- Fatto quando: test sulle voci di menu per ciascun ruolo; ogni schermata presente a 150 % senza
  overflow (DFE-11); la scala si ricorda dopo il riavvio; la tastiera percorre il login e il
  menu senza mouse (prova a mano).
- Note per riprendere: —

### P9 – Utenze
- Stato: Da fare
- Specifiche: 7.7, 7.8; README del backend («Indirizzi»: `/utenti`)
- Cosa: elenco, creazione, modifica (nome, cognome, ruolo), disattivazione, riattivazione,
  reimpostazione della password e **richiesta del codice di primo accesso** (mostrato una sola
  volta, copiabile, non conservato). Regole di D2-27 applicate dall'interfaccia (nessuno si
  disattiva o cambia il ruolo di sé stesso; le utenze AMM solo all'AMM) e comunque verificate
  dalle risposte dell'API (`OPERAZIONE_SU_SE_STESSI`).
- File: `lib/features/utenze/`, `test/features/utenze/`.
- Fatto quando: test sulle scritture (con `versione`, `X-Operazione`, conflitto di versione che
  fa rileggere), sui ruoli (L1 vede e modifica, L2 e L3 non vedono la voce), sulla scheda del
  codice che non lo conserva; prova a mano.
- Note per riprendere: —

### P10 – Dispositivi e registro delle modifiche
- Stato: Da fare
- Specifiche: 7.5, 7.7, 7.8; README del backend (`/dispositivi`, `/registro`)
- Cosa: dispositivi (solo AMM): elenco, nome, «sede», revoca e riammissione, con avvisi
  `PC_GIA_REVOCATO` e `PC_NON_REVOCATO`; registro (L1 e AMM): voci dalla più recente, filtri,
  pagina successiva con `prima_di`, «+» del fuso scritto `%2B`.
- File: `lib/features/dispositivi/`, `lib/features/registro/`, `test/…`.
- Fatto quando: test su paginazione e filtri, su `OPERAZIONE_SU_PC_IN_USO`, sui ruoli (il
  registro non si apre a L2 e L3, i dispositivi solo all'AMM); i valori «riservato» delle
  password si mostrano come arrivano; prova a mano.
- Note per riprendere: —

### P11 – Chiusura della fase
- Stato: Da fare
- Specifiche: righe del backend citate dai passi
- Cosa: `README.md` del client (come si installa, si configura e si avvia, che cosa fa), prova a
  mano completa contro il backend locale (elenco dei passaggi nel README, uno per funzione e per
  ruolo), piano e tabella delle fasi allineati, **Richieste al backend** riportate all'utente.
- File: `README.md`, `docs/piani/`.
- Fatto quando: `.\scripts\verifica.ps1`, eseguita da Claude, passa e l'utente riporta la prova
  a mano completata; merge in `develop` proposto.
- Note per riprendere: —

## Richieste al backend
Non si modificano file del backend da questo piano: l'utente decide se e dove portarle.

| # | Cosa manca o non va | Perché serve al client | Stato |
|---|---|---|---|
| R-1 | Nessun indirizzo scrive `utente.scala_testo` (il login lo restituisce; la modifica delle utenze lo esclude, D2-28). È già previsto: RF-21 è in fase 7 del backend (D3-1, D3-4) | Le Specifiche vogliono la scala come preferenza dell'utente, valida su ogni postazione; senza l'indirizzo la scala resta della postazione. L'utente decide se anticiparlo in una fase del backend prima della 7 | Da decidere dall'utente |

## Diario
| Data | Passo | Esito | Commit proposto |
|---|---|---|---|
| 04/12/2026 | — | Piano scritto: metodo adattato al vincolo «Claude non lancia flutter/dart/git», fasi del client agganciate al contratto del backend, FE-1 con DFE-1 … DFE-17 in proposta e passi P1 … P11. Nessun progetto Flutter, nessun codice. Verifica non eseguita (solo documentazione) | `docs(piani): aggiunge il piano di avvio del client Flutter` |
| 14/12/2026 | — | Creato `CLAUDE.md` del client (anticipato da P3). README dei piani: comandi allineati al `CLAUDE.md` globale, quattro voci per le decisioni da confermare, riporto nel registro D-nn. Allineati ai nuovi comandi la premessa delle Decisioni, DFE-12 (nuova alternativa, ancora Proposta), P2, P3 e P11. Nessun codice | `docs: aggiunge le istruzioni di progetto e allinea i piani ai comandi consentiti` |
