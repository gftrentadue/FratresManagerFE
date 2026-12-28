# Fase FE-1 – Fondamenta, accesso, utenze, dispositivi, registro

Branch: `feature/fase_1` (da `develop`) · Specifiche: 3 (Vincoli), 7.2, 7.3, 7.5 (online;
solo predisposizione per il lavoro senza rete), 7.7, 7.8 · Requisiti: RF-20, RF-21 (scala del
testo), RNF-07, RNF-15, RNF-10 (italiano; l'uso rapido da tastiera è in seguito) ·
Backend: fase 2 conclusa (README, sezioni «Indirizzi», «Autenticazione», «Scritture», «Registro»,
«Errori»)

## Stato attuale
- **Fase FE-1 conclusa** (28/12/2026). P1 … P11 sono **Fatti**.
- `verifica` (502 test), `integrazione` (24 prove), compilazione release e giro breve di prove a mano superati.
- Prossima azione: l'utente fa il commit e il merge di `feature/fase_1` in `develop`; poi si scrive il piano di
  FE-2.
- In attesa dell'utente: niente (R-4 risolta il 28/12/2026).

## Obiettivo e confini
Alla fine della fase il client Windows: si collega all'API indicata da un file di configurazione;
mostra sempre se è collegato al Server e, se non lo è, non lascia lavorare; permette login, primo
accesso e uscita; applica la scala del testo (85–150 %) e ha l'uso di base della tastiera; mostra le funzioni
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
| Calendario, prenotazioni, contatti, elenco, avvisi | FE-3 | È un blocco a sé; al 14/12/2026 il contratto è nel README del backend |
| Giornata in tempo reale (SSE) | FE-4 | È un blocco a sé; il canale ora esiste (README «Coda e tempo reale») |
| Copia locale SQLite, coda delle operazioni, `GET /modifiche`, calcolo di idoneità in Dart | FE-5 | 7.5 «in seguito»; il client online legge `idoneo_oggi` e `ferma_oggi` dall'API |
| Chiavi UUID generate dalla postazione (5.1) | FE-5 | Oggi l'API assegna `id` e matricola (il corpo di `POST /donatori` non accetta `id`) |
| App Android, accesso da fuori sede, RF-27, HTTPS con certificato interno | In seguito | Requisiti e Specifiche |

## Punti del contratto da tenere presenti
Letti nel README e nel codice del backend il 04/12/2026 e ricontrollati nel README il 14/12/2026;
se il backend cambia, il README vince.
- **Intestazioni.** `X-Dispositivo` (UUID dell'installazione, uguale a quello del login) in ogni
  richiesta; `Authorization: Bearer <token>` dopo il login; `X-Operazione` (UUID nuovo) in ogni
  scrittura **tranne** login, primo accesso, uscita, richiesta del codice di primo accesso e
  battito dei PC di sede (FE-5).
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
- **Lavoro in sospeso.** Disattivazione, reimpostazione della password, revoca di un PC e
  `sede: false` possono rispondere 409 `LAVORO_IN_SOSPESO` (dettagli `dispositivo`, `operazioni`,
  `silenzioso`): si chiede conferma e si ripete con `conferma_lavoro_in_sospeso: true` e lo
  **stesso** `X-Operazione`.
- **Lavoro senza rete (FE-5).** Il login restituisce anche `pc_di_sede` e `credenziale_offline`,
  l'uscita accetta `mantieni_sessione` (DFE-7: in FE-1 non si usano). Alcuni indirizzi rispondono
  403 `DISPOSITIVO_NON_DI_SEDE`.

## Decisioni
Scelte che le Specifiche non fissano; vanno confermate prima del codice che ne dipende. «Alt.» è
l'alternativa scartata. Vincolo comune a tutte: Claude non può lanciare `dart run` (quindi
`build_runner`), `flutter run` né `git` (README dei piani, «Chi esegue cosa»).

| # | Domanda | Proposta | Stato | Rif. |
|---|---|---|---|---|
| DFE-1 | Che cosa c'è in FE-1 e che cosa no? | Come nella tabella «Fuori da questa fase»: Windows desktop, solo online, con le predisposizioni di DFE-10. Tastiera: solo il comportamento di base (Tab tra i campi, Invio per accedere) e Ctrl +, Ctrl −, Ctrl 0 (RNF-13); l'uso rapido da tastiera è in seguito (RNF-10). Alt.: includere subito la piattaforma Android nel progetto (costa poco ora, ma il client non si prova su Android prima di RNF-06) | Confermata (14/12/2026) | 3, 7.5, RNF-06 |
| DFE-2 | Nome del progetto Flutter e organizzazione | `flutter create --project-name fratres_manager --org it.fratres --platforms=windows .` (nome del pacchetto Dart e identificativo dell'app non si cambiano senza fatica). Alt.: `fratres_manager_fe`, altra `--org` (l'utente indica il dominio che preferisce) | Confermata (14/12/2026) | — |
| DFE-3 | Gestione dello stato | `flutter_riverpod` (senza il generatore `riverpod_generator`), provider scritti a mano. Alt.: `bloc`, `provider` | Confermata (14/12/2026) | — |
| DFE-4 | Navigazione | `go_router`, con `redirect` per login e ruolo. Alt.: `Navigator` a mano, `auto_route` (richiede generazione) | Confermata (14/12/2026) | 7.7 |
| DFE-5 | Client HTTP | `dio`, con intercettori per intestazioni ed errori, in un livello sottile scritto a mano. Alt.: pacchetto `http`; client generato dal documento OpenAPI di `/api/v1/docs` (scartato: richiede un generatore che Claude non può lanciare, e rende i tipi opachi) | Confermata (14/12/2026) | 7.2 |
| DFE-6 | Modelli e serializzazione | Classi Dart 3 immutabili scritte a mano con `fromJson`/`toJson`; nessun `freezed`, `json_serializable`, `build_runner`. Alt.: `freezed` (meno codice, ma ogni modifica ai modelli richiede che l'utente lanci `dart run build_runner`) | Confermata (14/12/2026) | vincolo |
| DFE-7 | Il token resta tra un riavvio e l'altro? Il token non scade e dà accesso a dati sanitari; le postazioni di sede sono condivise tra volontari; le Specifiche escludono il blocco per inattività (RNF-15), non dicono nulla sul riavvio | **Token solo in memoria**: a ogni avvio dell'app si rifà il login. Niente archivio protetto, una dipendenza in meno. Alla chiusura della finestra l'app prova a fare l'uscita. In FE-1 non si invia mai `mantieni_sessione` e non si salva `credenziale_offline`. Alt.: token in `flutter_secure_storage` (Credential Manager di Windows), l'app si riapre già collegata | Confermata (14/12/2026) | RNF-15, 7.8 |
| DFE-8 | Configurazione e dati della postazione | Due file JSON in `%LOCALAPPDATA%\FratresManager\` (per utente di Windows ma **non** nel profilo che si sposta con l'utente da un PC all'altro): `config.json` (indirizzo dell'API; in sviluppo se manca vale `http://127.0.0.1:8000/api/v1`; lo scrive chi installa) e `postazione.json` (UUID del dispositivo generato al primo avvio e conservato, ultima scala del testo, nome del computer). L'UUID identifica il **PC**, che l'amministratore registra come «sede» e può revocare (D2-3, D2-12): un profilo itinerante lo porterebbe su un'altra macchina. L'indirizzo `http://` si accetta solo verso `localhost` e `127.0.0.1` (RNF-07); negli altri casi l'app lo rifiuta con un messaggio chiaro. I PC della sede hanno un solo account Windows (confermato il 14/12/2026). Alt.: `%PROGRAMDATA%`, utile solo con più account; file accanto all'eseguibile; `--dart-define` (richiede una compilazione per installazione, contro «file di configurazione» di 7.2) | Confermata (14/12/2026) | 7.2, D-309, D2-3 |
| DFE-9 | Struttura delle cartelle | Per funzione: `lib/core/` (configurazione, API, errori, tema, scala, connessione, interfaccia, navigazione), `lib/features/<area>/` (accesso, utenze, dispositivi, registro) ognuna con `dati/` (repository), `dominio/` (modelli), `interfaccia/` (schermate); nomi in italiano come le Specifiche (`donatore`, `giornata`, `prenotazione`). Alt.: per livelli (`models/`, `services/`, `screens/`) | Confermata (14/12/2026); aggiunta `navigazione/` con DFE-51 e `interfaccia/` (widget comuni) con P9 (18/12/2026) | convenzioni BE |
| DFE-10 | Che cosa si predispone ora per il lavoro senza rete? | Solo due punti di appoggio: (a) ogni funzione legge e scrive tramite un'interfaccia `Repository` oggi realizzata dall'API; (b) tutte le scritture passano da un unico `ServizioScrittura` che crea `X-Operazione` e `ora_modifica`, e ripete la richiesta con lo **stesso** UUID dopo un errore di rete o un timeout, senza coda salvata. Nessun SQLite, nessun `GET /modifiche`. Alt.: niente predisposizione (più semplice, ma la fase FE-5 toccherebbe ogni schermata) | Confermata (14/12/2026) | 7.5, D2-4 |
| DFE-11 | Come si prova il client? | `flutter test`: prove su modelli, livello API (con un server finto scritto a mano come adattatore di `dio`, senza pacchetti in più) e schermate (widget test). Prova della scala: ogni schermata si apre a 150 % (`TextScaler.linear(1.5)`, finestra 1280×720) e il test fallisce se c'è un overflow. In più una **prova a mano** per fase, contro il backend locale con i dati di sviluppo, scritta nel passo di chiusura, che controlla anche i testi troncati. Alt.: `integration_test` automatico contro il backend (richiede database e API avviati dal test: oltre FE-1) | Confermata (14/12/2026) | RF-21, RNF-10 |
| DFE-12 | Quale verifica completa? | `scripts\verifica.ps1` del client, scritto ed eseguito da Claude (può lanciarlo anche l'utente): `flutter pub get`, `dart format .` (riscrive i file e ne elenca i cambiati, che vanno nello stesso commit), `flutter analyze`, `flutter test`. Regole di analisi: `flutter_lints` più `strict-casts`, `strict-inference`, `strict-raw-types`. Alt.: la verifica controlla soltanto la formattazione (`dart format --set-exit-if-changed .`, come `ruff format --check` del backend) e Claude formatta prima di lanciarla | Confermata (14/12/2026) | CLAUDE.md BE |
| DFE-13 | Branch e primo commit | Come il backend: `master` (versioni rilasciate), `develop`, `feature/…`. Il branch della fase è `feature/fase_1`, creato dall'utente; `master` e `develop` esistono già; su `master` vanno solo le versioni rilasciate. Alt.: lavorare direttamente su `develop` | Confermata (14/12/2026) | CLAUDE.md BE |
| DFE-14 | Come si cambia la scala del testo? Le Specifiche (3, «Vincoli») vogliono la preferenza in `utente.scala_testo` e, prima del login, l'ultimo valore della postazione; il login la restituisce, ma nessun indirizzo la scrive perché RF-21 è assegnato alla fase 7 del backend (D3-1, D3-4) | In FE-1 la scala si legge dal login e si cambia in locale (Ctrl +, Ctrl −, Ctrl 0 e un selettore), salvando l'ultimo valore in `postazione.json`; il salvataggio in `utente.scala_testo` aspetta l'indirizzo che il backend ha in programma per la fase 7: **Richiesta al backend R-1**, la scelta dell'utente è se anticiparlo. **Temporaneamente**, finché manca l'indirizzo, il valore della postazione prevale su quello ricevuto al login (altrimenti ogni accesso annullerebbe la scelta): deroga a RNF-13, registrata come D-474 (suggerimento nelle Specifiche, da accettare). Livelli 85, 100, 115, 130, 150 %. Alt.: rimandare tutta la scala a FE-6 | Confermata (14/12/2026); **superata da DFE-45 (18/12/2026)**: la scala è dell'utente e il Server è la fonte (`PUT /accesso/scala-testo` esiste nel branch `feature/fase_7` del backend); D-474 non va più proposta | RF-21, 3, 5.7 |
| DFE-15 | Lingua, date e numeri | Solo italiano (`flutter_localizations`, `intl`), date `gg/mm/aaaa` e ore a 24 ore nell'interfaccia; all'API date ISO 8601 con offset scritte da un formattatore proprio (vedi «Date»); fuso del PC | Confermata (14/12/2026) | 7.2 |
| DFE-16 | Come si rileva il collegamento? | Indicatore sempre visibile (collegato / non collegato, non la qualità) basato su `GET /stato` ogni 5 secondi, come il ripiego del tempo reale delle Specifiche; due tentativi consecutivi falliti = «non collegato» e una copertura che blocca le schermate finché il Server non risponde; al ritorno si riprende dove si era. Alt.: dedurlo solo dalle richieste fallite (non si accorge di una caduta mentre l'utente non fa nulla) | Confermata (14/12/2026) | 3, 7.2, 7.5 |
| DFE-17 | Tema, componenti e che cosa vede LIVELLO_3 | Material 3 con tema denso da desktop, `NavigationRail` laterale, voci di menu dal ruolo (L1/AMM: utenze, registro; AMM: dispositivi), nessuna libreria di componenti in più. L3 vede dopo l'accesso una pagina «Nessuna funzione disponibile in questa versione» finché non c'è FE-3. Alt.: `fluent_ui` (aspetto Windows, ma non riusabile su Android) | Confermata (14/12/2026) | 7.7, RNF-06 |
| DFE-18 | Quando e come si provano insieme client e backend? | Prove di integrazione **automatiche** in Dart, senza interfaccia, contro il backend vero (cartella `test_integrazione/`, fuori da `verifica.ps1`): `scripts\integrazione.ps1` avvia il backend di prova (comando di R-2), aspetta `GET /stato` sulla porta di prova, lancia `flutter test test_integrazione` e ferma il server. Struttura costruita in FE-1 (P7-bis), casi aggiunti a ogni fase, giro completo alla fine di **ogni** fase. Database dedicato `fratres_fe_test` (lo crea l'utente una volta), solo dati sintetici, riportato pulito una volta per giro; i test usano nomi unici. Lo script lancia solo sottocomandi `flutter` e `dart` consentiti: l'hook non vede ciò che uno script esegue. Alt. scartate: solo in FE-1, FE-4 e FE-5; prove automatiche anche dell'interfaccia (`integration_test`, apre una finestra) | Confermata (14/12/2026) | DFE-11, DFE-12, R-2 |
| DFE-19 | Che cosa si predispone ora per l'app Android? | Non si crea la piattaforma Android. Le parti che dipendono da Windows stanno separate: file della postazione e nome del PC dietro un'interfaccia (P4), scelta del menu in un solo punto (P8). Da affrontare quando si farà l'app: disposizione per telefono, scala del testo combinata con quella di sistema (RNF-13), certificato interno (da verificare se va incluso nell'app). Alt.: non predisporre nulla e adattare allora | Confermata (14/12/2026) | 7.2, RNF-06 |
| DFE-20 | Come si genera l'UUID (dispositivo in P4, `X-Operazione` in P5)? | `flutter pub add uuid`, versione 4: il pacchetto è già scaricato come dipendenza indiretta, ma importarlo senza dichiararlo farebbe fallire `flutter analyze`. Alt.: funzione scritta a mano con `Random.secure` | Confermata (14/12/2026) | 7.5, D2-3 |
| DFE-21 | Come distingue l'app sviluppo e produzione quando manca l'indirizzo (DFE-8)? | Indirizzo predefinito solo nelle compilazioni di debug (`kDebugMode`); in release e profile `config.json` mancante è un errore. Un file presente ma malformato, illeggibile o senza indirizzo è un errore in ogni modalità. Alt.: variabile `--dart-define` da impostare alla compilazione per l'installazione (se la si dimentica, il PC cerca il Server su sé stesso) | Confermata (14/12/2026) | DFE-8, D-309 |
| DFE-22 | Che forma ha `config.json` e quali indirizzi si accettano? | `{"indirizzo_api": "…/api/v1"}`; l'indirizzo deve finire con `/api/v1` (una `/` finale si toglie), altrimenti errore con il valore atteso; `http://` solo verso `localhost`, `127.0.0.1` e `[::1]`, `https://` verso qualsiasi host; chiavi in più ignorate. Alt.: aggiungere da sé `/api/v1` quando manca; escludere `[::1]`, come è scritto DFE-8 | Confermata (14/12/2026) | DFE-8, RNF-07 |
| DFE-23 | Che cosa succede se `postazione.json` è danneggiato? | Errore chiaro con il percorso del file, che l'app non riscrive: l'UUID si genera solo se il file manca. Una scala fuori dai livelli vale 100 senza errore; il file si scrive in un temporaneo poi rinominato. Alt.: rigenerare da sé (l'app parte, ma il PC diventa sconosciuto al Server e perde il segno «sede») | Confermata (14/12/2026) | D2-3, D2-12 |
| DFE-24 | Da dove viene il nome del computer e quando si aggiorna? | `Platform.localHostname`, riletto a ogni avvio e riscritto in `postazione.json` se è cambiato. Alt.: variabile `%COMPUTERNAME%`; salvarlo solo al primo avvio (un PC rinominato conserverebbe il nome vecchio) | Confermata (14/12/2026) | DFE-8, D2-13 |
| DFE-25 | Chi crea l'operazione di scrittura (`X-Operazione` e `ora_modifica`)? Con DFE-10 il servizio la creava a ogni chiamata, ma dopo i tentativi automatici falliti un «Riprova» dell'operatore avrebbe mandato un UUID nuovo, e il Server avrebbe potuto applicare due volte una scrittura già riuscita | Un oggetto `Operazione` (UUID + `ora_modifica`, fissati quando l'operatore agisce) lo crea la schermata con `ServizioScrittura.nuovaOperazione()` e lo conserva finché la scrittura non riesce o l'operatore rinuncia; `esegui(operazione, …)` lo riusa nei tentativi automatici, nel «Riprova» e nel reinvio per `LAVORO_IN_SOSPESO` (con `conferma_lavoro_in_sospeso: true` nel corpo). Vale anche per la coda di FE-5. Alt.: il servizio crea l'UUID a ogni chiamata (più semplice, con il rischio di doppia scrittura) | Confermata (16/12/2026) | DFE-10, 7.5, README BE «Scritture» |
| DFE-26 | Tentativi automatici e tempi | Timeout: connessione 5 s, ricezione e invio 15 s; `GET /stato` (P6) 3 s. Solo le **scritture** ritentano da sole, solo su rete caduta o timeout: 3 tentativi in tutto, pause di 1 s e 3 s, sempre con la stessa operazione. Nessun ritento su risposte del Server (503 compreso), su letture, login e uscita (alla chiusura della finestra, un solo tentativo). Un certificato rifiutato non si ripete. Alt.: ritentare anche i 503 (sicuro con lo stesso UUID, ma DFE-10 parla solo di rete e timeout); altri numeri | Confermata (16/12/2026) | DFE-10, DFE-16 |
| DFE-27 | Serve un'interfaccia `Repository` di base (testo di P5)? | No: un'interfaccia vuota non serve a niente. DFE-10(a) è rispettata da un'interfaccia per funzione con la sua realizzazione sull'API (`RepositoryUtenze` e `RepositoryUtenzeApi`…), scritte in P9 e P10; in P5 c'è `ClientApi`, che le realizzazioni useranno. Alt.: una classe base `RepositoryApi` comune | Confermata (16/12/2026) | DFE-10 |
| DFE-28 | Quando finisce la sessione? Il login sbagliato è un 401 `CREDENZIALI_NON_VALIDE`, un PC revocato riceve 403 `DISPOSITIVO_REVOCATO` su ogni richiesta | Decide il **codice**, non lo stato HTTP: `NON_AUTENTICATO` e `DISPOSITIVO_REVOCATO` (con un token in uso) chiudono la sessione, `CREDENZIALI_NON_VALIDE` no. `ClientApi` riceve due funzioni (token, «sessione non valida»); in P5 il token sta in `tokenSessioneProvider` e la funzione lo toglie; P7 progetta il resto della sessione e il `redirect`. Alt.: un oggetto sessione con flusso di eventi già in P5 (P7 rischia di rifarlo) | Confermata (16/12/2026) | DFE-7, README BE «Errori» |
| DFE-29 | Come si scrivono le date verso l'API | Sempre `±HH:MM`, anche per UTC (`+00:00`, non `Z`), secondi interi; le date ricevute si portano nel fuso del PC. Il cursore `prima_di` del registro si ripassa com'è arrivato. Alt.: `Z` per UTC | Confermata (16/12/2026) | DFE-15 |
| DFE-30 | Il ritento automatico di Riverpod | Disattivato: `retry: nessunRitento` in `ProviderScope` e `ProviderContainer`, così un errore dell'API si mostra subito e non si ripete di nascosto. Alt.: lasciare il comportamento predefinito (fino a 10 ripetizioni) | Confermata (16/12/2026) | DFE-3 |
| DFE-31 | In quale passo si collega la configurazione all'avvio? | In P5, come ultima parte: `main()` chiama `avvia(AmbienteWindows.daSistema)` (`lib/avvio.dart`), che legge `config.json` e `postazione.json` e apre l'app con la configurazione nei provider; se un file è sbagliato mostra solo una schermata col messaggio. Alt.: un passo nuovo P6-bis prima di P7 | Confermata (16/12/2026) | DFE-8, DFE-21 |
| DFE-32 | Che cosa conta come «non collegato»? `GET /stato` risponde 200 `{versione, database: "ok"}` oppure 503 `DATABASE_NON_RAGGIUNGIBILE` | È collegato solo con 200 e il corpo atteso. Rete assente, timeout, 503, qualsiasi altro stato o corpo illeggibile contano come tentativo fallito. Il testo della copertura distingue «Server non raggiungibile» da «Server raggiungibile ma database non raggiungibile». Alt.: contare solo rete e timeout (con il database fermo l'indicatore resterebbe verde e ogni schermata darebbe errore) | Confermata (16/12/2026) | RNF-12, DFE-16, README BE «Indirizzi» |
| DFE-33 | Stato all'avvio, prima della prima risposta di `/stato` | L'app parte «in verifica» con la copertura già attiva («Mi collego al Server…»); la prima risposta valida la toglie. La regola dei due tentativi falliti di fila vale solo per passare da collegato a non collegato, così un errore isolato durante il lavoro non blocca nessuno. Intervallo sempre di 5 secondi: dalla caduta del Server alla copertura passano da 5 a circa 13 secondi. Alt.: partire «collegato» (per circa 10 secondi si potrebbe provare ad accedere senza Server); intervallo più corto dopo il primo fallimento | Confermata (16/12/2026) | RNF-12, DFE-16, DFE-26 |
| DFE-34 | Com'è fatta la copertura | Strato sopra il `Navigator`, nel `builder` dell'app: assorbe mouse e tastiera e non cambia pagina, quindi un modulo aperto resta com'è e al ritorno del collegamento si riprende da lì. Mostra il motivo (DFE-32), l'indirizzo del Server preso dalla configurazione (testo selezionabile) e un pulsante «Riprova ora» che fa subito un controllo; sta senza overflow a 150 %. Alt.: sostituire la schermata con una pagina «non collegato» (perde i moduli aperti, contro DFE-16) | Confermata (16/12/2026) | RNF-12, DFE-16, RF-21 |
| DFE-35 | Indicatore: posizione e uso prima di P8 | Barra sottile in fondo alla finestra, su ogni schermata anche al login: pallino colorato e scritta «Collegato» / «Non collegato» (il colore non è l'unica informazione). In P6 servizio, barra e copertura stanno in `lib/core/connessione/` e si collegano al guscio provvisorio di `lib/avvio.dart`, così si vedono già con il backend acceso o spento; in P8 si spostano nel `builder` di `MaterialApp.router` senza cambiarli. Prova a mano facoltativa: l'utente spegne il backend locale e guarda la copertura. Alt.: indicatore nel menu laterale (non si vede al login); rimandare tutto il collegamento a P8 | Confermata (16/12/2026) | RNF-12, DFE-17 |
| DFE-36 | Che testo mostra la copertura quando il Server risponde, ma non come da contratto? (pagina d'errore di un proxy, indirizzo sbagliato in `config.json`, corpo diverso da `{versione, database: "ok"}`, errori del Server diversi da `DATABASE_NON_RAGGIUNGIBILE`) | Un terzo motivo, «Risposta inattesa dal Server»: «Il Server ha risposto in modo inatteso (stato N). Avvisare l'amministratore di sistema.». Un certificato rifiutato ha il suo (`ErroreRete`, «Certificato del Server non valido»). Conta come tentativo fallito, come in DFE-32. Alt.: due soli testi (DFE-32) e questi casi sotto «non raggiungibile», che manda l'operatore a controllare la rete quando il guasto è altrove | Confermata (16/12/2026) | DFE-32, RNF-12 |
| DFE-37 | Un PC revocato può restare bloccato dal controllo di `/stato`? | Non serve nessuna regola: letti README («Senza login») e codice del backend (`src/fratres/api/rotte/stato.py`, branch `develop`), `GET /stato` usa solo la sessione del database, non controlla `X-Dispositivo` né il token e non c'è un middleware che lo faccia. Un PC revocato vede quindi la copertura sparire e legge la revoca al login. Alt. scartata: deroga che conta come «collegato» un 403 `DISPOSITIVO_REVOCATO` su `/stato` (non può accadere). Da rivedere se il backend cambia | Chiusa, nessuna regola (16/12/2026) | DFE-28, README BE «Indirizzi» |
| DFE-38 | Il router entra già in P7? Il piano di P7 chiede la protezione delle schermate dal `redirect`, ma `MaterialApp.router` era in P8 | Sì. Il guscio provvisorio di `lib/avvio.dart` diventa `MaterialApp.router`, con `GuscioConnessione` già nel suo `builder` (sposta DFE-35, che lo rimandava a P8). Rotte `/accesso`, `/accesso/primo` e `/` (pagina protetta provvisoria: «Accesso eseguito come Nome Cognome (ruolo)» e «Esci»). Il `GoRouter` si crea una volta sola, con `refreshListenable` alimentato dalla sessione (niente `ref.watch` della sessione nella creazione); il `redirect` risponde `null` se si è già nella pagina giusta; `/accesso/primo` senza un primo accesso in corso rimanda a `/accesso`. In P8 restano tema, `NavigationRail`, voci per ruolo, scala del testo e tastiera. Alt.: router in P8 e in P7 un `Navigator` provvisorio (la protezione andrebbe rifatta e «dopo l'uscita nessuna schermata protetta è raggiungibile» non sarebbe provabile) | Confermata (18/12/2026) | DFE-4, DFE-28, DFE-35 |
| DFE-39 | Come si tiene la sessione, e che cosa fa il client quando il Server la chiude | `sessioneProvider` è la fonte unica: token, `id`, `nome`, `cognome`, `nomeUtente`, ruolo (enum dei quattro ruoli) e scala del testo. `tokenSessioneProvider` diventa un valore ricavato dalla sessione. La funzione «sessione non valida» di `ClientApi` riceve il token usato dalla richiesta e chiude la sessione **solo se coincide con quello attuale** (modifica al codice di P5: un 401 tardivo di una richiesta col token vecchio toglierebbe il token nuovo). Se il Server chiude la sessione, il login mostra «La sessione è terminata: …» con il messaggio del Server; i moduli aperti si perdono. Ruolo sconosciuto = `ErroreRispostaNonValida` e token non salvato; `scala_testo` fuori dai livelli vale 100 (DFE-23); `credenziale_offline` non si legge e `pc_di_sede` non si tiene (sono di FE-5). Il doppio invio dell'accesso si blocca nel notifier, non solo nell'interfaccia: se arrivano due risposte vale la prima. Alt.: token e sessione separati come in P5 (due stati che possono divergere); lasciare la funzione com'è, accettando il difetto del 401 tardivo | Confermata (18/12/2026) | DFE-7, DFE-28, 7.8 |
| DFE-40 | Come si fa il primo accesso | Dopo il 409 `PRIMO_ACCESSO_RICHIESTO` si apre una schermata con **solo** nuova password e conferma (il codice è già stato scritto nel campo password del login). Il codice sta solo in memoria, in un provider che si distrugge da solo: mai nel router (`extra`), su disco o nel log; si cancella dopo il successo, con «Indietro», alla chiusura della sessione e della finestra. Il nome utente è quello esatto della richiesta che ha ricevuto il 409 e non si modifica. `POST /accesso/primo` con `nome_utente`, `codice`, `password`, `conferma_password`, `nome_dispositivo`; la risposta è quella del login, quindi si entra senza un secondo accesso. `PASSWORD_DIVERSE` si mostra sotto la conferma e `PASSWORD_NON_VALIDA` sotto la password, con il testo del Server (il Server segnala un errore alla volta, prima il primo; nessuno dei due consuma il codice). `CREDENZIALI_NON_VALIDE`, `UTENZA_BLOCCATA`, `DISPOSITIVO_REVOCATO` e `UTENZA_DISATTIVATA` riportano al login con il messaggio (un codice rigenerato nel frattempo conta come tentativo fallito e può portare al blocco). Alt.: chiedere di nuovo il codice sulla seconda schermata (più digitazioni, nessun vantaggio: resta comunque in memoria) | Confermata (18/12/2026) | 7.8, README BE «Autenticazione» |
| DFE-41 | Che cosa fa «Esci» | Si legge il token e si chiude subito la sessione locale (l'operatore torna al login senza aspettare); poi `POST /accesso/uscita` con quel token passato **esplicitamente** (parametro nuovo di `ClientApi.chiedi`, che esclude la funzione «sessione non valida»), senza `mantieni_sessione` (DFE-7), un solo tentativo (DFE-26), esito ignorato e nessun errore mostrato. Perché: chiudendo prima e inviando dopo, la richiesta partirebbe senza `Authorization` e il Server non revocherebbe nulla; con un token già non valido il 401 farebbe comparire «La sessione è terminata» dopo un'uscita voluta. Se il Server non risponde il token è comunque già scartato dalla memoria. Il pulsante sta nella pagina provvisoria e passa al menu in P8. Alt.: aspettare la risposta prima di tornare al login (l'operatore resta bloccato se il Server cade); avvisare se l'uscita fallisce | Confermata (18/12/2026) | DFE-7, DFE-26, 7.8 |
| DFE-42 | Che cosa succede alla chiusura della finestra | `AppLifecycleListener(onExitRequested)` alla radice dell'app: senza sessione, o con il Server non raggiungibile, si esce subito; altrimenti si prova l'uscita con un limite esterno di 3 s (il timeout di `chiedi` vale per ogni fase) e poi `AppExitResponse.exit`. Un solo `Future` condiviso: un secondo clic sulla «X» non fa partire una seconda uscita. **Limiti**: il motore Flutter di Windows avvisa solo per la chiusura dell'ultima finestra («X», Alt+F4), non per spegnimento o disconnessione di Windows, Gestione attività, crash o stop di `flutter run`: in quei casi la sessione resta valida sul Server (il token non scade), ma il token non esiste più da nessuna parte. Da riguardare in P9 e P10: uscita con una scrittura in corso. Sulla «X» senza collegamento con una scrittura in corso vale DFE-69; se la scrittura finisce con la domanda aperta vale DFE-71. Da qui, su Linux, si prova solo la logica con un test; la prova sulla finestra è **a mano su Windows**. Alt.: nessuna uscita alla chiusura (contro DFE-7); attesa più lunga | Confermata (18/12/2026) | DFE-7, DFE-26, RNF-15 |
| DFE-43 | Modulo di login e messaggi | Nome utente (spazi tolti ai lati, al massimo 100 caratteri) e password (mai ritagliata, al massimo 200, nascosta, senza correzione automatica né suggerimenti), con il pulsante **«mostra password»** (anche per nuova password e conferma del primo accesso; la password torna nascosta a ogni invio; raggiungibile con Tab). Invio invia il modulo; il pulsante è disattivato durante la richiesta; campi vuoti bloccati dal client. Dopo `CREDENZIALI_NON_VALIDE` la password si svuota, il nome resta e il focus va alla password. Per i codici del piano e per ogni altro codice si mostra il messaggio del Server in un riquadro sopra il modulo; rete e risposta illeggibile usano i testi di `errore_api.dart`. Suggerimento sotto la password: «Al primo accesso scrivere qui il codice ricevuto». `nome_dispositivo` = nome del computer troncato a 100 code point, `null` se vuoto. Il focus torna al primo campo quando il collegamento ritorna (nota di P6). Mai password o codice in `print`, log o testi di errore; nessun `LogInterceptor` di dio; controller svuotati e chiusi dopo l'esito. Il nome utente non si ricorda tra un avvio e l'altro. «Mostra password» non è nelle Specifiche: va riportato come suggerimento (7.8, RNF-15). Alt.: ricordare l'ultimo nome utente in `postazione.json` (su un PC condiviso lascia scritto chi ha lavorato per ultimo) | Confermata (18/12/2026) | 7.8, RNF-15, DFE-1, DFE-36 |
| DFE-44 | Che cosa si fa quando l'utente non può provare a mano un passo (lavoro da remoto, senza il PC Windows)? | Il passo con la prova a mano resta «In corso» e la prova va nella tabella «Prove a mano in sospeso»; si prosegue con i passi che non ne dipendono (P8, P9, P10), con i test, i test di widget a 150 % e la rilettura dell'Advisor (Opus) a fine passo. P7-bis (database, comando R-2, `scripts\integrazione.ps1`) e P11 aspettano il PC. Le prove in sospeso si fanno in un'unica sessione prima di P11, che le include. Alt.: fermarsi finché non c'è il PC (nessun rischio nuovo, ma niente avanzamento); segnare «Fatto» senza la prova (contro la regola dei piani) | Confermata (18/12/2026) | README dei piani, «Chi esegue cosa» |
| DFE-45 | Da dove viene la scala del testo, quando cambia e dove vive (sostituisce DFE-14) | La scala è dell'utente. Senza sessione (avvio, login, primo accesso) vale 100 %; prima del login si può cambiare (Ctrl +, Ctrl −, Ctrl 0, selettore) ma la scelta vale solo fino al login e non si salva. Con la sessione vale `utente.scala_testo` ricevuto dal Server (100 % per un utente nuovo), anche se prima del login era stata cambiata (PC condiviso: la scelta di A non finisce nelle preferenze di B). Una modifica dopo il login si applica subito e si salva sul Server con `PUT /accesso/scala-testo` (DFE-46). All'uscita, a ogni chiusura della sessione (anche decisa dal Server) e alla chiusura della finestra si torna a 100 %. **Il PC non conserva la scala**: `postazione.json` non ha più `scala_testo` (si ignora se presente), si tolgono `Postazione.scalaScelta`, `ArchivioPostazione.salvaScala` e le loro prove (P4). Da riportare nelle Specifiche (RNF-13) come suggerimento: «prima del login vale l'ultimo valore della postazione» e «una scelta senza rete si tiene sulla postazione» non valgono più; il README del backend (`feature/fase_7`, D7-70) dice ancora così, l'utente decide se allinearlo. Alt.: la scelta fatta prima del login resta dopo il login (il testo non si rimpicciolisce all'accesso, ma sul PC condiviso si salverebbe nelle preferenze di un altro); ricordare l'ultima scala sul PC (scartata dall'utente) | Confermata (18/12/2026) | RNF-13, RF-21, DFE-14, R-1 |
| DFE-46 | Come si salva la scala sul Server (`PUT /accesso/scala-testo`, `feature/fase_7` del backend: valore assoluto, ripetibile, senza `X-Operazione`, `ora_modifica` e `versione`, vince l'ultima scelta, nessuna voce nel registro) | La modifica si applica subito e si invia dopo circa 1 s senza altre modifiche, un invio alla volta e solo se il valore è diverso dall'ultimo noto al Server (login o ultimo salvataggio); mai senza sessione. Ripetizione come DFE-26: 3 tentativi, pause di 1 s e 3 s, solo su rete caduta o timeout, nessun ritento sulle risposte del Server (la richiesta non ha `X-Operazione`, quindi non passa dal servizio delle scritture). Se fallisce: 401 e `DISPOSITIVO_REVOCATO` chiudono la sessione come sempre, senza avviso in più; ogni altro errore lascia la scala applicata per la sessione e mostra un avviso nella barra in fondo («Scala del testo non salvata: al prossimo accesso tornerà il valore precedente»), tolto al primo salvataggio riuscito; nessuna coda su disco (DFE-10), ma si ritenta quando il collegamento ritorna, finché la sessione c'è. La scala si può cambiare anche sotto la copertura. «Esci»: si chiude subito la sessione locale (DFE-41) e in sottofondo, con il token esplicito, prima il salvataggio in sospeso (al massimo 3 s) poi `POST /accesso/uscita`; alla chiusura della finestra stessa sequenza nel limite di 3 s di DFE-42. Sessione chiusa dal Server o cambio di utente: il salvataggio in sospeso si scarta e ogni invio porta il token di chi ha cambiato la scala. Alt.: salvare a ogni modifica (raffica di richieste e rischio di risposte fuori ordine); salvare solo all'uscita (una chiusura anomala perde la scelta); tornare al valore salvato se l'invio fallisce (il testo salta indietro mentre si lavora) | Confermata (18/12/2026) | DFE-45, DFE-26, DFE-41, DFE-42, README BE «Dimensione del testo» |
| DFE-47 | Come si applica la scala all'interfaccia e che rapporto ha con la scala di Windows | Nel `builder` di `MaterialApp.router`, fuori da `GuscioConnessione`, un `MediaQuery.copyWith(textScaler: TextScaler.linear(scala / 100))` sempre presente, anche al 100 %, così l'albero non cambia struttura (nessun modulo si perde, nota di P6); barra e copertura scalano insieme al resto. **La scala del gestionale sostituisce quella di Windows**, non la moltiplica (chi ha «Testo più grande» in Windows non vede più quell'effetto nel gestionale). Si scala solo il testo (RNF-13): icone e misure fisse no, quindi ogni schermata ha la prova a 150 % senza overflow in 1280×720. `SchermataErroreConfigurazione` resta alla scala di sistema (appare prima di postazione e utente). Alt.: moltiplicare per la scala di Windows con un tetto (come su Android, RNF-13: da valutare con l'app Android); scalare anche icone e misure con un fattore di layout (la finestra 1280×720 si riempirebbe troppo presto) | Confermata (18/12/2026) | RNF-13, DFE-45, DFE-34 |
| DFE-48 | Scorciatoie Ctrl +, Ctrl −, Ctrl 0 | Un gestore globale della tastiera (`HardwareKeyboard.instance.addHandler`, registrato nello stato dell'app e tolto alla chiusura), che non dipende dal focus: funziona su ogni schermata, nei campi di testo e **sotto la copertura** (eccezione dichiarata a «la copertura assorbe la tastiera», DFE-34). Ctrl + e Ctrl − passano al livello successivo o precedente (85, 100, 115, 130, 150 %; agli estremi non succede nulla), Ctrl 0 riporta a 100 %. Tasti: «+» sul tasto `+` (italiana), su `=` con o senza Maiusc (americana) e sul tastierino; «−» sul tasto `-` e sul tastierino; «0» sul tasto `0` e sul tastierino (con BlocNum). Condizione: Ctrl premuto e Alt no (su tastiera italiana AltGr è Ctrl+Alt). Conta solo la pressione, non la ripetizione; la combinazione è consumata. Dopo il login ogni modifica passa dal salvataggio di DFE-46. Tab e Invio al login (P7) si ricontrollano nel guscio nuovo. Alt.: scorciatoie dentro le pagine con `CallbackShortcuts` (non funzionano sotto la copertura né al primo avvio); anche Ctrl + rotella (si può aggiungere dopo); più livelli per pressione o sulla ripetizione | Confermata (18/12/2026) | RNF-13, DFE-1, DFE-34 |
| DFE-49 | Il selettore della scala | Nella barra in fondo, a destra di «Collegato», su ogni schermata (login e primo accesso compresi) e attivo anche sotto la copertura (la barra sta fuori dalla copertura): pulsanti semplici **A−** e **A+** (icone `text_decrease` e `text_increase`, etichette «Riduci il testo (Ctrl −)» e «Ingrandisci il testo (Ctrl +)») e la scritta «Testo N %»; A− disattivato a 85 %, A+ a 150 %; raggiungibili con Tab, azionati con Invio o Spazio; nessun menu a tendina né tooltip (la barra è fuori da ogni `Overlay`). `BarraConnessione` riceve uno spazio a destra, riempito in `app.dart` con il selettore di `lib/core/scala/`: **estende la barra di P6** (DFE-35 diceva «senza cambiarla»). L'avviso di salvataggio non riuscito (DFE-46) sta nella stessa barra, a sinistra del selettore, e va a capo a 150 %. Alt.: menu a tendina con i cinque livelli (richiede un `Overlay` alla radice, che tocca la struttura protetta di DFE-34 e DFE-35); selettore nel menu laterale e nella pagina di login (controllo doppio, assente per i ruoli senza menu); solo scorciatoie (chi usa il mouse non trova come ingrandire) | Confermata (18/12/2026) | RNF-13, DFE-14, DFE-35, DFE-46 |
| DFE-50 | Voci di menu per ruolo (e L2, che DFE-17 non copriva) | Una sola funzione `vociMenu(Ruolo)` in `lib/core/navigazione/` (voce = percorso, etichetta, icona), nell'ordine Utenze, Registro, Dispositivi: LIVELLO_1 → Utenze, Registro; AMMINISTRATORE_SISTEMA → Utenze, Registro, Dispositivi; **LIVELLO_2 e LIVELLO_3 → nessuna voce** (L2 non ha utenze, registro né dispositivi, Specifiche 7.7; le sue funzioni arrivano con FE-2). Chi non ha voci vede la pagina «Nessuna funzione disponibile in questa versione» con nome, ruolo ed «Esci»: DFE-17 la prevedeva solo per L3, ora vale anche per L2. Senza voci, e con una sola, non c'è `NavigationRail` (Flutter ne vuole almeno 2). La stessa lista decide anche quali pagine un ruolo può aprire: un percorso non presente in `vociMenu(ruolo)` riporta alla pagina principale (i permessi veri restano sull'API). Etichette «Utenze», «Registro», «Dispositivi» («utenza» è il termine del backend; le Specifiche 7.7 dicono anche «utenti»). Nessuna voce disattivata o «in arrivo». Alt.: menu con tutte le voci e quelle non permesse disattivate; «Utenti» invece di «Utenze»; una voce «Inizio» per L2 e L3 | Confermata (18/12/2026) | 7.7, DFE-17, DFE-19 |
| DFE-51 | Guscio, rotte e cartella | **Guscio** (`GuscioApp`): una riga con a sinistra una colonna di larghezza fissa (circa 256 px: il `NavigationRail` esteso che occupa lo spazio e, sotto e fuori dal rail, nome e cognome, ruolo ed «Esci» con testo che va a capo) e a destra la pagina; con meno di 2 voci niente colonna (DFE-50). Se con questa versione di Flutter il rail non regge 150 % in 1280×720, si dice all'utente prima di cambiare approccio. **Rotte**: un `ShellRoute` per `/utenze`, `/registro`, `/dispositivi` con pagine segnaposto «In preparazione» che P9 e P10 sostituiscono, più `/` per le sessioni senza voci; il `GoRouter` resta creato una volta sola (DFE-38). **Reindirizzamenti**: `destinazione()` riceve anche il ruolo; con la sessione `/accesso`, `/accesso/primo`, `/`, ogni percorso sconosciuto e ogni percorso non permesso portano **direttamente** alla prima voce del ruolo (per L2 e L3 resta `/`), senza catene; resta la prova «dopo l'uscita nessuna pagina protetta, nemmeno con `go('/')`». «Esci» chiama il servizio di P7 (DFE-41); la pagina provvisoria di P7 sparisce. **Cartella nuova** `lib/core/navigazione/` (voci, guscio, segnaposto, pagina «nessuna funzione»): si aggiornano DFE-9 e «Struttura del codice» del `CLAUDE.md`; i segnaposto `lib/core/scala/scala.dart` e `lib/core/tema/tema.dart` si cancellano quando arrivano i primi file veri. Alt.: `StatefulShellRoute` (ogni voce conserva il suo stato: utile per i moduli di P9 e P10, si può passare più avanti); cartella `lib/features/guscio/` o tutto in `app.dart`; nome ed «Esci» come `trailing` del rail (con 150 % il blocco può uscire dal rail) | Confermata (18/12/2026) | DFE-17, DFE-19, DFE-38, DFE-50 |
| DFE-52 | Tema e localizzazione italiana | Material 3, solo tema chiaro (`themeMode: light`, non segue Windows), `ColorScheme.fromSeed` con un seme **blu** (valore di partenza `0xFF1F5A8C`, da affinare alla prova a mano), `VisualDensity.compact`, carattere di default della piattaforma. Il rosso è riservato a ciò che è un problema («Non collegato», pallino della barra, riquadri d'errore), così un errore non si confonde con un pulsante. **Su richiesta dell'utente il cambio di colore deve essere semplice**: tutti i colori scelti da noi stanno in un solo file, `lib/core/tema/colori.dart` (il seme e i colori di stato della barra di collegamento: collegato, in verifica, non collegato, oggi fissi in `BarraConnessione`); `lib/core/tema/tema.dart` ha la funzione `temaApp()` che li usa; cambiare il colore dell'associazione vuol dire modificare una riga. Localizzazione (DFE-15): `locale: Locale('it')`, `supportedLocales: [Locale('it')]` e i delegati; nessuna inizializzazione aggiuntiva delle date. Prove: contrasto delle coppie principali (testo su fondo, su pulsante principale, riquadro d'errore) almeno 4,5:1, colore principale ed errore distinguibili, menu contestuale di un campo in italiano. Alt.: seme rosso Fratres (identità forte, ma errori e pulsanti principali si somigliano; si può usare il rosso come accento); densità standard; tema scuro che segue Windows (non richiesto, raddoppia le prove a 150 %) | Confermata (18/12/2026) | DFE-15, DFE-17, 7.2 |
| DFE-53 | Prove di P8 e cosa resta alla prova a mano | **Automatiche** (`verifica.ps1`): (1) voci di menu per i 4 ruoli, percorso iniziale per ruolo, percorsi non permessi o sconosciuti verso la prima voce, dopo l'uscita nessuna pagina protetta nemmeno con `go('/')`; (2) scala: 100 % prima del login, una modifica prima del login non parte come salvataggio e dopo il login vale la scala del Server, dopo «Esci» e dopo una sessione chiusa dal Server si torna a 100 %, `scala_testo` in `postazione.json` ignorato, «si ricorda dopo il riavvio» diventa «con una nuova `avvia` e lo stesso utente vale la scala che il Server finto restituisce»; (3) salvataggio con orologio e server finti: un solo `PUT` dopo circa 1 s per più modifiche, corpo `{"scala_testo": n}`, `Authorization` e `X-Dispositivo` presenti e `X-Operazione` assente, nessun `PUT` se il valore è uguale, 3 tentativi con pause di 1 s e 3 s, nessun ritento su 422 o 503, avviso nella barra e ritento al ritorno del collegamento, «Esci» invia prima il `PUT` e poi l'uscita, scarto dopo un 401, il salvataggio di una sessione vecchia non tocca quella nuova; (4) il `TextScaler` arriva a barra, copertura e schermate e la struttura dell'albero non cambia con la scala; (5) scorciatoie (DFE-48: Alt, ripetizione, sotto la copertura) e selettore (DFE-49); (6) **ogni schermata a 150 % in 1280×720** con la scala ottenuta dal percorso vero (il Server finto restituisce 150 al login): login, primo accesso, copertura, guscio per L1 e AMM (nomi lunghi), pagina senza funzioni per L2 e L3, i tre segnaposto, barra con l'avviso; il test fallisce con un overflow; (7) tema: contrasto, colore principale ed errore distinguibili, menu contestuale in italiano, colori di stato della barra da `colori.dart`; (8) si tolgono i test di P4 su `scalaScelta` e `salvaScala` e si aggiornano `avvio_test` e le prove dell'app. **A mano su Windows** (tabella «Prove a mano in sospeso»): scorciatoie e pulsanti A−/A+, aspetto e testi non tagliati a 150 %, giro completo con il backend locale su `feature/fase_7` (cambio, uscita, rientro, un altro utente, backend spento), Tab e Invio al login. P7-bis ha un caso in più: il `PUT` della scala contro il backend vero. Alt.: test a 150 % con un `MediaQuery` forzato (più rapido, non prova il percorso reale); provare tutti e cinque i livelli (lento, 85 % e 100 % non hanno rischi di overflow); rinviare la prova della scala a P11 | Confermata (18/12/2026) | DFE-11, DFE-44, DFE-45 … DFE-52 |
| DFE-54 | Come si presenta la pagina Utenze | Elenco a tutta larghezza (tabella) con colonne **Cognome e nome**, **Nome utente**, **Ruolo**, **Stato**, nell'ordine del Server (cognome, nome); campo «Cerca» che filtra l'elenco già letto (nome, cognome, nome utente); le utenze disattivate restano in elenco, in grigio, con «Disattivata» e un interruttore «Mostra le disattivate» (acceso). **Stato** dai campi del Server: `attivo` falso → «Disattivata»; attiva con `deve_impostare_password` → «In attesa del primo accesso»; `bloccato_fino_a` nel futuro → «Bloccata fino alle hh:mm del gg/mm/aaaa» (in più); altrimenti «Attiva». L'utenza dell'operatore ha «(tu)». Pulsanti «Nuova utenza» e «Aggiorna». Toccare una riga (o Invio) apre la **finestra «Utenza»** con i dati e le azioni (DFE-55); creazione e modifica sono finestre. Alt.: pannello fisso a destra (a 150 % toglie troppo spazio all'elenco); menu ⋮ su ogni riga; elenco senza ricerca né interruttore. Grigio delle disattivate: DFE-76 | Confermata (18/12/2026) | 7.8, DFE-17, DFE-51 |
| DFE-55 | Chi può fare cosa, nell'interfaccia | Le azioni si calcolano da ruolo dell'operatore, stato e identità della riga, in una sola funzione (`azioniConsentite`). **Nuova utenza**: L1 e AMM; il ruolo si sceglie tra LIVELLO_1, LIVELLO_2, LIVELLO_3, e AMMINISTRATORE_SISTEMA solo se opera un AMM. **Utenza AMM vista da un L1**: la riga c'è ma senza azioni, con la nota «Riservata all'amministratore di sistema». **Utenza dell'operatore**: solo «Modifica» di nome e cognome; il ruolo non si cambia, «Disattiva» e «Reimposta» non ci sono (nota «Non si può fare su sé stessi: lo chiede a un altro responsabile»). Azioni per stato: **Modifica** sempre; **Disattiva** e **Reimposta password** se attiva; **Riattiva** se disattivata; **Genera codice** se attiva e in attesa del primo accesso. Un'azione non ammessa **non sparisce**: resta disattivata con la ragione scritta sotto (si legge anche con la tastiera e a 150 %). I controlli del Server (`OPERAZIONE_SU_SE_STESSI`, `PERMESSO_NEGATO`) restano l'ultima parola: si mostra il suo messaggio. Alt.: nascondere le azioni non ammesse; nessun controllo nel client | Confermata (18/12/2026) | 7.7, 7.8, D2-27 (D-154) |
| DFE-56 | Creazione e modifica | **Creazione**: nome e cognome (spazi ai lati tolti, 1–100 caratteri, almeno una lettera o cifra) e ruolo; il nome utente lo calcola il Server (nome.cognome, con numero se esiste), il client non lo propone né lo prova a indovinare. Dopo la creazione si rilegge l'elenco, si mostra «Utenza creata: nome utente …» e si offre subito «Genera il codice di primo accesso» (DFE-59). **Modifica**: nome, cognome e ruolo; si inviano solo i campi cambiati con la `versione` letta; «Salva» disattivato se non è cambiato niente; il nome utente non cambia (si vede e non si modifica). Errori del Server (`NOME_TROPPO_LUNGO`, `NOME_UTENTE_GIA_USATO`, `DATI_NON_VALIDI`…) con il messaggio del Server nella finestra, che resta aperta con i dati scritti. Alt.: proporre il nome utente nel client (due calcoli da tenere uguali); modifica in riga. Quando compaiono gli errori dei campi: DFE-73 | Confermata (18/12/2026) | 7.8, D2-27 |
| DFE-57 | Letture, scritture e conflitti | L'elenco si legge all'apertura della pagina, dopo ogni scrittura riuscita e con «Aggiorna»; nessun aggiornamento a tempo (le Specifiche non lo prevedono per le utenze). Se la lettura fallisce: messaggio e «Riprova», senza svuotare l'ultimo elenco buono. Ogni azione è un'`Operazione` (DFE-25) fissata al clic su «Conferma» e conservata finché riesce o l'operatore annulla: il «Riprova» dopo i tre tentativi di rete (DFE-26) la riusa; durante l'invio i pulsanti sono disattivati. Se la risposta ha una versione diversa da quella inviata più uno (`richiedeRilettura`) o il Server dice `VERSIONE_NON_VALIDA`, si rilegge l'elenco e si avvisa «L'utenza era stata modificata da un altro operatore: controlla i dati»; `NON_TROVATO` rilegge e lo dice. Un avviso del Server (`avviso`) si mostra come informazione. Alt.: aggiornamento ogni 30 secondi; rilettura solo dopo un conflitto. Testo dell'avviso dopo una scrittura riuscita: DFE-75 | Confermata (18/12/2026) | DFE-25, DFE-26, README BE «Scritture» |
| DFE-58 | Conferme, disattivazione, reimpostazione e `LAVORO_IN_SOSPESO` | **Disattiva**, **Reimposta password** e **Riattiva** chiedono conferma con le conseguenze scritte: disattivazione = l'utente esce subito e non può accedere, si riattiva quando serve; reimpostazione = la password non vale più, le sue sessioni si chiudono, serve un nuovo codice; riattivazione = torna al primo accesso, la password di prima non vale più. Se il Server risponde 409 `LAVORO_IN_SOSPESO` (un PC di sede ha ancora operazioni di quell'utente da inviare) si mostra il suo messaggio con PC e numero di operazioni (`dettagli`: `dispositivo`, `operazioni`, `silenzioso`) e due scelte: **«Procedi comunque»** (stessa `X-Operazione`, `conferma_lavoro_in_sospeso: true`) o **«Annulla»** (l'operazione si abbandona). Alt.: nessuna conferma per la riattivazione; confermare in un solo passo (i dettagli del lavoro in sospeso si saprebbero solo dopo) | Confermata (18/12/2026) | 7.8, README BE «Per chi amministra», DFE-25 |
| DFE-59 | Codice di primo accesso: richiesta e visualizzazione | La richiesta (`POST /utenti/{id}/codice-primo-accesso`) è l'unica **senza** `X-Operazione`: ogni risposta è un codice nuovo che annulla il precedente. Per questo **non si ripete da sola** su rete caduta: se non si sa l'esito, il messaggio dice «Non so se il codice è stato generato: generane uno nuovo» e il pulsante resta. Il codice compare **una sola volta** in una finestra con testo grande, a spaziatura larga e in carattere a spaziatura fissa (maiuscole, minuscole e cifre si distinguono), con «Copia» (copia il codice senza spazi) e la scritta «Il codice non si può rileggere: consegnalo ora all'utente». Si chiude solo con «Ho consegnato il codice» (niente Esc né clic fuori). Il codice vive solo nella finestra: non va in provider, log, `print`, messaggi d'errore né test con valori veri; se la sessione finisce o la finestra si chiude sparisce. Offerto dopo creazione, riattivazione e reimpostazione. Alt.: chiusura libera (si perde per distrazione); codice mascherato con «Mostra»; ritento automatico (rischio di un codice mai visto). «Copia» e svuotamento degli appunti: DFE-74 | Confermata (18/12/2026) | 7.8, D-151, D-156, RNF-15 |
| DFE-60 | Prove di P9 | **Automatiche** (`flutter test`, dati sintetici): modello `Utenza` e stato; `RepositoryUtenze` su Server finto (indirizzi, corpi con `versione`, `ora_modifica`, `X-Operazione`, nessuna `X-Operazione` per il codice); `azioniConsentite` per ruolo, stato e identità (tabella completa); pagina: elenco, ricerca, interruttore; creazione, modifica (solo campi cambiati); conflitto di versione che rilegge; «Riprova» con la stessa operazione; `LAVORO_IN_SOSPESO` con «Procedi comunque» (stessa operazione + conferma) e «Annulla»; codice mostrato una volta, non ripetuto su rete caduta, non rimasto in provider né negli errori; L2 e L3 senza voce (P8); 150 % senza overflow su elenco e finestre. **A mano** (tabella «Prove a mano in sospeso»): giro completo con backend `feature/fase_7`: creare, generare il codice, primo accesso, disattivare, riattivare, reimpostare, conflitto tra due PC. Alt.: prove di integrazione di P7-bis estese ora | Confermata (18/12/2026) | DFE-11, DFE-44 |
| DFE-61 | Come si presenta la pagina Dispositivi | Tabella nell'ordine del Server (nome) con **Nome**, **Sede** (Sì/No), **Stato** («Attivo» o «Revocato il gg/mm/aaaa»), **Ultimo uso** («Mai» se manca); revocati in elenco, in grigio; il PC in uso ha «(questo PC)» (id della riga = `Postazione.idDispositivo`). Pulsante «Aggiorna»; nessun «Nuovo» (un PC si annota al primo login), nessuna ricerca né interruttore (pochi PC). Riga o Invio aprono la finestra «PC» con «Annotato da» e «il» e le azioni. Lettura all'apertura, dopo ogni scrittura e con «Aggiorna»; un errore non svuota l'ultimo elenco (come DFE-57). Alt.: ricerca e interruttore come in Utenze; revocati nascosti. Grigio dei revocati: DFE-76 | Confermata (27/12/2026) | 7.5, 7.7, DFE-54 |
| DFE-62 | Azioni su un PC | **Rinomina** (1–100 caratteri, spazi ai lati tolti, «Salva» spento se non cambia), **Metti «sede»** o **Togli «sede»**, **Revoca** se attivo, **Riammetti** se revocato; ciascuna è una richiesta a sé. Un'azione non ammessa resta spenta con la ragione (DFE-55): «sede» su un PC revocato, «Revoca» sul PC in uso. Alt.: un unico modulo nome più «sede» (un `LAVORO_IN_SOSPESO` fermerebbe anche il nome) | Confermata (27/12/2026) | 7.5, D2-3, DFE-55 |
| DFE-63 | Conferme, `LAVORO_IN_SOSPESO`, avvisi e conflitti sui PC | Conferma con le conseguenze scritte per tutte le azioni tranne «Rinomina»: revoca (le sessioni del PC si chiudono, da lì non si accede, perde «sede»), riammissione (torna senza «sede», le sessioni restano chiuse), metti «sede» (il PC potrà tenere una copia locale dei dati, anche sanitari, quando ci sarà il lavoro senza rete), togli «sede» (non potrà più lavorare senza rete). `LAVORO_IN_SOSPESO` come DFE-58 («Procedi comunque», stessa operazione); la riammissione non manda `conferma_lavoro_in_sospeso`. `PC_GIA_REVOCATO` e `PC_NON_REVOCATO` sono riuscite: si mostra l'avviso, che prevale su «modificato da un altro operatore», e si rilegge. `PC_REVOCATO`, `VERSIONE_NON_VALIDA` e `NON_TROVATO` chiudono la finestra e rileggono. Alt.: nessuna conferma per «sede» e riammissione | Confermata (27/12/2026) | 7.5, DFE-57, DFE-58 |
| DFE-64 | I pezzi di P9 che servono anche ai PC | Si spostano in `lib/core/` la scrittura di una finestra (`InvioScrittura`, `LavoroInSospeso`) in `core/api/` e `FinestraProtetta` in `core/interfaccia/`, con i testi su «utenza» passati dalla funzione; la parte generica della finestra di conferma diventa comune in `core/interfaccia/` (l'offerta del codice di primo accesso resta nelle utenze). Le prove di P9 restano verdi. Alt.: `dispositivi` importa da `features/utenze`; copia del codice | Confermata (27/12/2026) | DFE-9, DFE-25 |
| DFE-65 | Registro: elenco e pagine | Tabella dalla voce più recente: **Data e ora** (fuso del PC, con i secondi), **Autore** («—» se manca: comando sul Server o accesso con nome inesistente), **PC**, **Operazione**, **Tabella**. 50 voci per volta; in fondo «Carica precedenti» (`prima_di`); con meno di 50 voci «Non ci sono altre voci». «Aggiorna» riparte dall'alto; nessun aggiornamento a tempo. Un errore sulla pagina successiva tiene le voci lette e offre «Riprova»; le risposte di un filtro vecchio si scartano. Alt.: scorrimento che carica da sé; pagine avanti e indietro | Confermata (27/12/2026) | 7.8, DFE-29 |
| DFE-66 | Registro: dettaglio di una voce | Finestra con autore, PC, ora del Server, ora della modifica sulla postazione, versione, id della riga e una tabella **campo, prima, dopo** con i nomi dei campi e i valori come arrivano (compresi «riservato» e «anonimizzato»); un campo assente si distingue da uno vuoto; un valore sconosciuto non è mai un errore. Per un `CONFLITTO` una riga spiega che «prima» è il valore di un altro operatore, sovrascritto. Pulsante **«Modifiche di questa riga»** (filtra per tabella e riga), assente quando mancano (accessi ed esportazioni). I valori possono essere dati sanitari: restano solo in memoria finché la pagina è aperta, mai in log o testi d'errore. Alt.: nomi dei campi tradotti in italiano (un dizionario che cresce a ogni fase) | Confermata (27/12/2026) | 7.8, RNF-07 |
| DFE-67 | Registro: filtri | Autore (elenco da `GET /utenti`; se quella lettura fallisce il registro funziona lo stesso), Dal e Al (giorni, «Al» compreso: all'API la mezzanotte del giorno dopo, con `DateTime(a, m, g + 1)` per l'ora legale), Tabella a tendina (nomi delle tabelle di Specifiche 5.1 … 5.7, con etichette italiane; un nome sconosciuto si mostra com'è), Operazione a tendina quando c'è **R-3** (le Specifiche ne nominano solo alcune; fino ad allora niente tendina e valori grezzi). Il filtro per riga non si scrive a mano: arriva da «Modifiche di questa riga» nel dettaglio e da **«Modifiche nel registro»** nelle finestre «PC» e «Utenza» (quest'ultima tocca P9); si toglie dal suo segno sopra l'elenco. «Filtra» applica, «Azzera» toglie tutto. **28/12/2026**, R-3 risolta: tendina «Operazione» con i valori del README del backend e nomi in italiano anche nell'elenco e nel dettaglio (un valore sconosciuto si mostra com'è). Alt.: filtro per riga solo dal dettaglio (un'utenza o un PC si cercano scorrendo); copiare le operazioni dal codice del backend (contro la regola del contratto) | Confermata (27/12/2026) | 7.5, 7.8, R-3, DFE-29 |
| DFE-68 | Prove di P10 e ordine del lavoro | **Automatiche**, dati sintetici: modelli, repository sul Server finto (indirizzi, corpi, parametri, `%2B`), azioni per stato e PC in uso, conferme, `LAVORO_IN_SOSPESO`, `OPERAZIONE_SU_PC_IN_USO`, avvisi, paginazione e filtri, cambio di ora legale, L1 senza Dispositivi, L2 e L3 senza voci, 150 % in 1280×720. **A mano**: righe nuove in «Prove a mano in sospeso»; in P7-bis i casi dei PC e del registro. Il passo si divide: **P10** dispositivi (con DFE-64), poi **P10-bis** registro, un commit ciascuno. Alt.: un passo e un commit soli | Confermata (27/12/2026) | DFE-11, DFE-44 |
| DFE-69 | La «X» senza collegamento con una scrittura in corso | Con la copertura «Non collegato» (e in verifica) la «X» e Alt+F4 chiudono subito, senza domanda, anche se la domanda era già aperta: finirebbe sotto la copertura, senza modo di rispondere. Si aspetta solo un'uscita già partita. Limite: l'operatore non è avvisato che il salvataggio potrebbe non essere registrato. Alt.: la domanda sopra la copertura (tocca la struttura del guscio); lasciare com'è | Confermata (28/12/2026) | DFE-42 |
| DFE-70 | Salvataggio che finisce con la domanda di chiusura aperta | Ogni finestra di salvataggio chiude la propria rotta, non quella in cima (`core/interfaccia/chiudi_finestra.dart`): prima il `pop` colpiva la domanda e la finestra restava con i pulsanti spenti (riprodotto il 28/12/2026 su conferma, modulo utenza e nome del PC, poi corretto). La domanda, a scritture finite, si chiude da sola (DFE-71). Alt.: solo la chiusura da sé della domanda | Confermata (28/12/2026) | DFE-42, DFE-57 |
| DFE-71 | La domanda di chiusura quando il salvataggio finisce | La domanda «C'è un'operazione in corso» si chiude da sola quando non resta nessuna scrittura in volo, riuscita o no, e vale come «Resta»: l'app resta aperta, la sessione pure, e si vede l'esito. Vale per la «X», Alt+F4 ed «Esci»; per chiudere si preme di nuovo. Alt.: chiudere o uscire da sé appena finito (l'operatore non vedrebbe l'esito, nemmeno un errore) | Confermata (28/12/2026) | DFE-42, DFE-70 |
| DFE-72 | Il cursore al login quando il collegamento ritorna | Il login ricorda quale suo campo ha avuto il cursore per ultimo e al ritorno lo rimette lì; «Nome utente» solo se non ce n'è stato nessuno (avvio). Causa: con la finestra in secondo piano Flutter sospende il focus su `rootScope`, il guscio salva quello e il login, trovando uno scope, lo sposta su «Nome utente». Riprodotto il 28/12/2026 con un test (variante Windows: `AppLifecycleState.inactive`, copertura, ritorno, `resumed`); con l'app in primo piano il cursore resta al suo posto. Le altre finestre con la stessa sequenza non sono provate. Scartata dall'utente: il cursore su «Nome utente» rispetta DFE-43 («il focus torna al primo campo»), quindi non si cambia. Con la finestra in primo piano il cursore resta invece dov'era. Alt.: correggere nel guscio comune (`copertura_connessione.dart`), dove nasce il difetto, coprendo anche le altre finestre; lasciare «Nome utente» (testo attuale di DFE-43) | Scartata (28/12/2026) | DFE-34, DFE-43, prova a mano |
| DFE-73 | Quando diventano rossi i campi di «Nuova utenza» e «Modifica utenza» | Nessun errore finché non si preme «Crea utenza» o «Salva»; dopo un tentativo non valido l'errore sparisce mentre si corregge. Causa: `autovalidateMode: onUserInteraction` sul `Form`, che convalida tutti i campi al primo carattere (`finestra_modulo.dart`). Alt.: gli errori restano fino al clic successivo | Confermata (28/12/2026) | DFE-56, prova a mano |
| DFE-74 | Il codice di primo accesso nella cronologia degli appunti (Win+V) | «Copia» segna il testo come escluso dalla cronologia e dagli appunti nel cloud (formati di Windows `CanIncludeInClipboardHistory`, `CanUploadToCloudClipboard`, `ExcludeClipboardContentFromMonitorProcessing`), con poco codice C++ in `windows/runner` e senza pacchetti nuovi; `Clipboard.setData` di Flutter non lo permette. Anche lo svuotamento alla chiusura passa da lì: oggi `setData` con testo vuoto lascia una casella vuota nella cronologia. Alt.: stessi formati da Dart con i pacchetti `win32` e `ffi`; accettare il limite e tenere spenta la cronologia sui PC dell'associazione; togliere «Copia» | Confermata (28/12/2026) | DFE-59, prova a mano |
| DFE-75 | Testo dell'avviso quando l'azione riesce ma l'utenza era cambiata | Informazione (non errore): «L'utenza era cambiata dall'ultima lettura dell'elenco: controlla i dati.» Il Server aumenta la `versione` a ogni scrittura sulla riga, anche per il primo accesso, le password errate e il cambio di scala del testo; il client non può distinguerle dalla modifica di un altro operatore, che resta nel Registro come «Conflitto». Resta errore, col testo attuale, quando non è stato scritto niente. Alt.: lasciare com'è | Confermata (28/12/2026) | DFE-57, prova a mano |
| DFE-76 | Il grigio di PC revocati e utenze disattivate | Un grigio definito in `colori.dart`, chiaramente più tenue del testo normale e con contrasto almeno 3:1 sullo sfondo (in origine 4,5:1: schiarito il 28/12/2026 su richiesta dell'utente, dopo la prova); prima `onSurfaceVariant` quasi non si distingue. Alt.: anche il corsivo; un'icona nella riga | Confermata (28/12/2026) | DFE-52, DFE-54, DFE-61, prova a mano |

## Passi

### P1 – Decisioni di avvio
- Stato: Fatto (14/12/2026)
- Specifiche: 3, 7.2, 7.5, 7.7, 7.8
- Cosa: l'utente conferma o corregge DFE-1 … DFE-17 una per una; le confermate passano a
  «Confermata (data)».
- File: questo piano.
- Fatto quando: nessuna riga «Proposta» in tabella tra quelle che il passo successivo richiede
  (DFE-1, DFE-2, DFE-3 … DFE-6, DFE-8, DFE-13).
- Note per riprendere: —

### P2 – Creazione del progetto
- Stato: Fatto (14/12/2026)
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
- Stato: Fatto (14/12/2026)
- Specifiche: —
- Cosa: pacchetti di DFE-3 … DFE-5, DFE-15 e `flutter_lints` in `pubspec.yaml` (aggiunti con
  `flutter pub add`); `analysis_options.yaml` (DFE-12); `scripts\verifica.ps1`; completamento del
  `CLAUDE.md` del client (creato il 14/12/2026 con le regole di lavoro) con la struttura e i
  comandi del progetto; struttura di cartelle di DFE-9 con un file per cartella.
- File: `pubspec.yaml`, `analysis_options.yaml`, `scripts/verifica.ps1`, `CLAUDE.md`, `lib/`.
- Fatto quando: `.\scripts\verifica.ps1`, eseguita da Claude, passa sul progetto ancora vuoto.
- Note per riprendere (da P2, 14/12/2026):
  - Con questa versione di Flutter i widget Material stanno nel pacchetto `material_ui`
    (`import 'package:material_ui/material_ui.dart'`), aggiunto da `flutter create` in
    `pubspec.yaml`: è la libreria Material di DFE-17, non una libreria di componenti in più
    (verificato: pacchetto ufficiale del team Flutter, `github.com/flutter/packages`, 1.13.0
    da pub.dev; porta con sé `flutter_localizations` e `intl`, già previsti da DFE-15).
    La cartella `test/` è vuota: `flutter test` senza test può fallire, quindi `verifica.ps1`
    va provata dopo aver messo almeno un test. `README.md` è quello di esempio di
    `flutter create`: il README vero è in P11. Nome della finestra e del prodotto in
    `windows/runner/` restano `fratres_manager` come generati.
  - Per il README di P11 (requisiti di sviluppo): per compilare su Windows servono Visual
    Studio (2019 16.11 basta) con il carico di lavoro «Sviluppo di applicazioni desktop con
    C++» e il Windows 10 SDK; VS Code resta l'editor.

### P4 – Configurazione e dati della postazione
- Stato: Fatto (14/12/2026)
- Specifiche: 7.2, 7.5; D2-3, D2-13 del backend
- Cosa: lettura di `config.json` (errore chiaro e in italiano se manca l'indirizzo in produzione
  o se è malformato), generazione e conservazione dell'UUID del dispositivo, nome del computer,
  ultima scala del testo (DFE-8). L'accesso ai file della
  postazione e al nome del PC passa da un'interfaccia, con la sola realizzazione per Windows
  (DFE-19).
- File: `lib/core/configurazione/`, `test/core/configurazione/`.
- Fatto quando: test su file assente, malformato, indirizzo senza `/api/v1`, indirizzo `http://` non locale rifiutato, UUID generato una
  volta sola e riletto uguale; gli archivi si provano su una cartella temporanea, mai su
  `%LOCALAPPDATA%` dell'utente.
- Note per riprendere (da P3, 14/12/2026): per generare l'UUID nessuna decisione prevede un
  pacchetto. `uuid` c'è già come dipendenza indiretta (di Riverpod): prima del codice proporre se
  dichiararlo come dipendenza diretta o generare l'UUID con `Random.secure`.
  `test/avvio_test.dart` chiama il vero `main()`: quando l'avvio leggerà la configurazione, il
  test deve aprire il widget radice con una cartella temporanea o un archivio finto, per non
  toccare `%LOCALAPPDATA%`.

### P5 – Livello API, errori e scritture
- Stato: Fatto (16/12/2026)
- Specifiche: 7.3, 7.5; README del backend («Autenticazione», «Scritture», «Errori»)
- Cosa: client `dio` con `X-Dispositivo` e `Authorization`; busta degli errori
  (`{errore: {codice, messaggio, dettagli}}`) trasformata in un tipo `ErroreApi` con codice,
  messaggio da mostrare e dettagli; `avviso` delle risposte; `ServizioScrittura` (DFE-10:
  `X-Operazione`, `ora_modifica` con fuso, `versione`, ripetizione con lo stesso UUID dopo
  timeout o rete caduta); formattatore delle date con offset; 401 `NON_AUTENTICATO` che avvisa il
  resto dell'app. L'interfaccia `Repository` di base non c'è (DFE-27); in più il collegamento
  della configurazione all'avvio (DFE-31) e il ritento di Riverpod disattivato (DFE-30).
- File: `lib/core/api/`, `test/core/api/` (con il server finto di DFE-11).
- Fatto quando: test su: intestazioni giuste e assenti dove non servono (login, primo accesso,
  uscita, codice di primo accesso); errore con e senza dettagli; risposta con `avviso`; due
  invii dopo un timeout con lo stesso `X-Operazione`; UUID nuovo per un'operazione nuova; offset
  nella data (anche per un `DateTime` locale); 401; 503 e rete assente distinti.
- Note per riprendere (fatto): il codice è in `lib/core/api/` (`client_api.dart`, `servizio_scrittura.dart`,
  `operazione.dart`, `errore_api.dart`, `data_api.dart`, `provider_api.dart`) e `lib/avvio.dart`; il server
  finto è `test/core/api/server_finto.dart`, l'ambiente in memoria `test/ambiente_finto.dart`.
  Per i passi successivi:
  - **P6**: `ClientApi.chiedi(..., timeout: 3 s)` per `GET /stato`; nessun ritento sulle letture.
  - **P7**: il token è in `tokenSessioneProvider` (`imposta` al login, `togli` all'uscita); il client lo
    toglie da solo su `NON_AUTENTICATO` e `DISPOSITIVO_REVOCATO` (DFE-28), ma P7 può aver bisogno del
    motivo per mostrarlo: nel caso si estende la funzione «sessione non valida». Login, primo accesso e
    uscita passano da `ClientApi.chiedi` senza `idOperazione`, quindi senza `X-Operazione`.
  - **P8**: `lib/avvio.dart` ha un guscio provvisorio (`_AppProvvisoria`) da sostituire con
    `MaterialApp.router`; l'avvio resta com'è.
  - **P9 e P10**: la schermata crea l'`Operazione` quando l'operatore agisce e la conserva per il
    «Riprova» e per `LAVORO_IN_SOSPESO` (DFE-25); `ErroreServer.dettagli` è grezzo (lista per
    `DATI_NON_VALIDI` e per `LAVORO_IN_SOSPESO`); i parametri del registro si passano in
    `parametri` (il «+» esce come `%2B`).
  - I messaggi dell'`ErroreRete` e della risposta non valida sono in italiano; il testo di un
    `ErroreServer` è quello del Server.
  - Verifica in questo ambiente (Linux, Flutter come root): il `retry` di Riverpod è `Duration? Function(int, Object)`
    (controllato nel sorgente di 3.5.0). Il test sulle date locali non dipende dal fuso (provato con
    `TZ=Europe/Rome` e `America/New_York`).

### P6 – Indicatore di connessione e blocco
- Stato: Fatto (16/12/2026)
- Specifiche: 3, 7.5, RNF-12
- Cosa: servizio che interroga `GET /stato` ogni 5 secondi con timeout di 3 (DFE-16, DFE-26), senza
  login e senza ritento; barra con l'indicatore «Collegato» / «Non collegato» in fondo alla finestra;
  copertura che blocca le schermate quando non è collegato e le sblocca al ritorno. Regole di
  DFE-32 … DFE-35: collegato solo con 200 e corpo atteso; all'avvio «in verifica» con la copertura
  attiva; due tentativi falliti di fila per passare a non collegato; copertura sopra il `Navigator`,
  con motivo, indirizzo del Server e «Riprova ora». Si collega al guscio provvisorio di
  `lib/avvio.dart`.
- File: `lib/core/connessione/`, `test/core/connessione/`, `lib/avvio.dart`.
- Fatto quando: test con orologio finto su: avvio in verifica, collegato, un solo tentativo fallito
  (ancora collegato), due falliti (non collegato), 503 distinto dalla rete assente, ritorno,
  «Riprova ora»; la copertura assorbe i tocchi e la tastiera, non perde un modulo aperto e si vede
  a 150 % senza overflow; la barra c'è su ogni schermata. Prova a mano facoltativa (DFE-35).
- Note per riprendere (fatto):
  - Il codice è in `lib/core/connessione/`: `stato_connessione.dart` (`InVerifica`, `Collegato`,
    `NonCollegato` con `MotivoNonCollegato` e `verificaInCorso`), `servizio_connessione.dart`
    (`connessioneProvider`, `riprovaOra()`), `barra_connessione.dart`, `copertura_connessione.dart`
    (`GuscioConnessione`, da mettere nel `builder` dell'app). Le prove sono in
    `test/core/connessione/`; `ServerFinto` ha ora `Attende` e `accoda`.
  - **P7** (DFE-38, 18/12/2026): nel `builder` di `MaterialApp.router` basta `GuscioConnessione(child: child!)`, come in
    `_AppProvvisoria`; il guscio guarda `connessioneProvider` dal primo istante, quindi il servizio
    parte con l'app. Il `Navigator` resta sempre montato nello stesso punto: non toccare la
    struttura `Column > Expanded > Stack > [ExcludeSemantics > ExcludeFocus > child, copertura]`.
  - **P7**: un campo con `autofocus` montato sotto la copertura (primo avvio) non prende il focus
    perché `ExcludeFocus` lo vieta; quando la copertura sparisce il focus si ripristina solo se
    prima c'era. Il login deve chiedere il focus da sé (per esempio con un `FocusNode` e
    `requestFocus` quando `connessioneProvider` diventa `Collegato`) e provarlo con un test.
  - **Test**: `avvia(creaAmbiente, sostituzioni: [...])` accetta override; ogni test che apre l'app
    passa un `adattatoreApiProvider` con `ServerFinto` che risponde a `/stato`, altrimenti dio
    usa il `HttpClient` finto di flutter_test. Dio mette le richieste in coda su timer da zero
    secondi: nei widget test serve `pump(Duration.zero)` più volte, non `pump()`. Il contenitore
    dei test del servizio va chiuso dentro il corpo del test, prima del controllo dei timer.
  - Un solo controllo alla volta: se la richiesta precedente non è finita, lo scatto del timer si
    salta e «Riprova ora» non fa niente. «Riprova ora» tiene lo stato `NonCollegato` e imposta
    `verificaInCorso`, quindi la copertura non sfarfalla.
  - Prova a mano facoltativa (DFE-35): con il backend locale acceso l'app mostra «Collegato»; si
    spegne il backend e dopo circa 5–13 secondi compaiono la copertura e «Non collegato»; si
    riaccende e la copertura sparisce; con il testo al 150 % nulla si taglia.

### P7 – Accesso: login, primo accesso, uscita
- Stato: Fatto (28/12/2026: prova a mano superata)
- Specifiche: 7.8, RNF-15; README del backend («Autenticazione», «Errori»)
- Cosa: router e guscio (DFE-38); sessione e correzione di `ClientApi` (DFE-39); schermata di
  login; primo accesso (DFE-40); uscita (DFE-41); chiusura della finestra (DFE-42); modulo,
  «mostra password» e messaggi (DFE-43), con 401 `CREDENZIALI_NON_VALIDE`, 423 `UTENZA_BLOCCATA`,
  403 `DISPOSITIVO_REVOCATO`, 403 `UTENZA_DISATTIVATA`, 422 `PASSWORD_DIVERSE` e
  `PASSWORD_NON_VALIDA`. Niente `mantieni_sessione` né `credenziale_offline` (DFE-7). Nessuna
  password o codice in `print` o log.
- File: `lib/avvio.dart`, `lib/core/api/` (`client_api.dart`, `provider_api.dart`),
  `lib/features/accesso/` (`dati/`, `dominio/`, `interfaccia/`), `test/features/accesso/`,
  `test/avvio_test.dart`, `test/core/api/`.
- Fatto quando: test su ogni esito elencato sopra; la password non compare in nessun testo
  dell'albero dei widget (password sintetica); il 401 di una richiesta col token vecchio dopo un
  nuovo accesso non chiude la sessione nuova; l'uscita con il token già non valido non mostra
  «La sessione è terminata»; dopo l'uscita nessuna pagina protetta è raggiungibile, nemmeno con
  `go('/')`; `/accesso/primo` senza primo accesso in corso rimanda a `/accesso`; il doppio invio
  vale una volta; la logica della chiusura della finestra (senza sessione esce subito, un solo
  `Future`, limite di 3 s); `.\scripts\verifica.ps1` passa; **prova a mano su Windows** contro il
  backend locale con un'utenza sintetica creata dal comando di amministrazione: login, primo
  accesso, credenziali errate, «mostra password», Esci, chiusura con la «X» (il Server deve
  registrare l'uscita) e blocco del collegamento sul login (l'utente descrive l'esito).
- Note per riprendere (da P4, 14/12/2026): al login si invia `Postazione.nomeComputer` come
  `nome_dispositivo` (al massimo 100 caratteri per il backend). La prova a mano richiede che
  l'avvio legga già la configurazione: fatto in P5 (`lib/avvio.dart`).
- Note per riprendere (18/12/2026): il backend (`develop`) risponde a `POST /accesso/primo` come al
  login e a `POST /accesso/uscita` con 204 senza corpo; `PASSWORD_NON_VALIDA` ha `dettagli`
  `[{"difetto": …}]` (si usa il messaggio del Server). Il `GoRouter` va creato una sola volta.
  Test del guscio: aggiornare `test/avvio_test.dart` (non cambiare la struttura
  `Column > Expanded > Stack` di `GuscioConnessione`). In P8: tema, menu, scala e tastiera sopra
  questo router; la pagina protetta provvisoria si sostituisce.
- Note per riprendere (18/12/2026, codice scritto): file nuovi `lib/app.dart` (`App`, `routerProvider`,
  `destinazione()`, pagina provvisoria, `AppLifecycleListener`), `lib/core/api/sessione.dart`
  (`Sessione`, `Ruolo`; sta in `core/api` perché lo usa `ClientApi`), `lib/features/accesso/`
  (`dati/repository_accesso.dart`, `dati/servizio_accesso.dart`, `dominio/primo_accesso_in_corso.dart`,
  `interfaccia/` con login, primo accesso, `CampoPassword`, `RiquadroMessaggio`). `ClientApi`:
  la funzione «sessione non valida» riceve il token usato e `chiedi` ha `tokenEsplicito`. Test:
  `ServerPerPercorso` (coda di esiti per indirizzo) in `test/core/api/server_finto.dart`.
  **Scostamento da DFE-40**: `primoAccessoProvider` non è `autoDispose` (tra il 409 e l'apertura
  della schermata nessuno è in ascolto e il codice andrebbe perso); si toglie esplicitamente in
  ogni caso elencato nella decisione. Da fare in P8: tema, menu, scala e tastiera; localizzazione
  italiana di `MaterialApp` (testi dei menu contestuali dei campi) non c'è ancora. Da annotare per
  P9 e P10: uscita con una scrittura in corso. Invio nel campo nome utente sposta il fuoco alla
  password (non invia il modulo): da confermare con la prova a mano. Con la sessione ogni percorso
  sconosciuto porta a `/` (in P8 `destinazione()` va estesa alle pagine del menu). Da riportare come suggerimento nelle Specifiche:
  «mostra password» (7.8, RNF-15).

### P7-bis – Prove di integrazione col backend
- Stato: Fatto (28/12/2026)
- Specifiche: 7.2, 7.3; README del backend («Avvio», «Autenticazione», «Amministratore di sistema»)
- Cosa: `scripts\integrazione.ps1` e i primi casi di `test_integrazione/` (DFE-18): stato del
  Server, primo accesso dell'amministratore, login, uscita, credenziali errate, sessione chiusa.
  P9 e P10 aggiungono i propri casi (per P10: elenco dei PC, rinomina, «sede», revoca e
  riammissione di un secondo identificativo di PC, rifiuto della revoca del PC in uso, avviso di PC
  già revocato, `LAVORO_IN_SOSPESO` con i `dettagli` a elenco dopo un battito e reinvio con la conferma; per P10-bis:
  pagina successiva con `prima_di`, filtro tabella più riga dopo una modifica, `dal` e `al` con il fuso, 403 per L2).
  Prima servono il database `fratres_fe_test` e il comando di R-2.
- File: `scripts/integrazione.ps1`, `test_integrazione/`.
- Fatto quando: `.\scripts\integrazione.ps1`, eseguita da Claude, passa due volte di seguito,
  ogni volta partendo dal database pulito.
- Note per riprendere:
  - Uso: `.\scripts\integrazione.ps1`. **Cancella e ricrea** `fratres_fe_test`, avvia l'API di prova con il Python
    di `.venv` del backend (non con `uv run`), lancia le prove e la ferma. Un backend in un altro percorso si indica
    con `-Backend`; i log dell'API stanno in `build\integrazione\`.
  - Un solo file di ingresso, `test_integrazione/giro_test.dart`, chiama i casi di `casi/` in ordine: il primo
    accesso dell'amministratore si fa una volta sola e il registro va per ultimo. `ambiente.dart` ha `PcDiProva`,
    un PC con il client vero (servizi e repository, senza interfaccia) e il suo `X-Dispositivo`. Una fase nuova
    aggiunge un file in `casi/` e lo chiama da `giro_test.dart`.
  - La risposta a `POST /utenti` ha solo `id` e `versione`, come da contratto: il nome utente si legge
    dall'elenco, come fa l'app.
  - Non coperti qui: le schermate (restano alle prove di `test/` e a mano), il lavoro senza rete, il ritento dopo un
    errore di rete (coperto in `test/`), il blocco per troppi tentativi (423 `UTENZA_BLOCCATA`) e l'avviso
    `PC_NON_REVOCATO`.

### P8 – Guscio dell'app, ruoli, scala del testo e tastiera
- Stato: Fatto (28/12/2026)
- Specifiche: RF-21, 7.7, RNF-10, RNF-13; README del backend, branch `feature/fase_7` («Dimensione del testo»)
- Cosa:
  - **Scala** (DFE-45 … DFE-49): `scalaTestoProvider` (100 % senza sessione, `utente.scala_testo` con la
    sessione, 100 % a ogni chiusura della sessione); salvataggio con `PUT /accesso/scala-testo` (dopo circa 1 s,
    un invio alla volta, 3 tentativi, avviso nella barra, invio in sospeso prima dell'uscita); `MediaQuery` con
    `TextScaler` fuori da `GuscioConnessione` (sostituisce la scala di Windows); gestore globale
    Ctrl +, Ctrl −, Ctrl 0; selettore A−/A+ nella barra in fondo (con uno spazio a destra in `BarraConnessione`);
    si tolgono `Postazione.scalaScelta` e `ArchivioPostazione.salvaScala` (il PC non conserva la scala).
  - **Menu e guscio** (DFE-50, DFE-51): `vociMenu(Ruolo)`, `GuscioApp` con `NavigationRail` e blocco nome/ruolo/«Esci»,
    rotte `/utenze`, `/registro`, `/dispositivi` con segnaposto, pagina «nessuna funzione» per L2 e L3,
    `destinazione()` con il ruolo; cartella `lib/core/navigazione/` (DFE-9 e `CLAUDE.md` aggiornati).
  - **Tema e lingua** (DFE-52): `colori.dart` (seme blu e colori di stato), `temaApp()`, localizzazione italiana.
  - **Tastiera di base** (DFE-1): Tab e Invio al login nel guscio nuovo.
- File: `lib/core/scala/`, `lib/core/tema/` (`colori.dart`, `tema.dart`), `lib/core/navigazione/`,
  `lib/core/connessione/barra_connessione.dart`, `lib/core/configurazione/postazione.dart`,
  `lib/core/api/` (se serve), `lib/app.dart`, `lib/avvio.dart`, `CLAUDE.md`, `test/`.
- Fatto quando: le prove di DFE-53 passano (menu per ruolo, scala e salvataggio, scorciatoie e selettore, ogni
  schermata a 150 % senza overflow, tema); `.\scripts\verifica.ps1` passa; rilettura dell'Advisor (Opus);
  **prova a mano su Windows** (tabella «Prove a mano in sospeso»): il passo non è «Fatto» finché l'utente non ne
  riporta l'esito.
- Note per riprendere:
  - Il router e il guscio di connessione ci sono già (`lib/app.dart`, DFE-38); non toccare la struttura
    `Column > Expanded > Stack` di `GuscioConnessione`. `Sessione.scalaTesto` (già riportata a 100 se fuori
    dai livelli) e `Sessione.ruolo` sono pronti in `sessioneProvider`.
  - La barra sta fuori dal `Navigator` e dall'`Overlay` della copertura: niente menu a tendina, `PopupMenuButton`
    né `Tooltip` lì. La copertura toglie il focus: le scorciatoie vanno nel gestore globale (DFE-48).
  - `postazioneProvider` è un valore fisso (`overrideWithValue`): la scala non ci va (il client API lo guarda).
  - `PUT /accesso/scala-testo` non ha `X-Operazione`: non passa da `ServizioScrittura`; il ritento di DFE-46 si
    scrive per questo caso, con il token esplicito come l'uscita (DFE-41). Il contratto è nel README del
    backend su `develop`.
  - `NavigationRail`: almeno 2 voci, non scorre; prima di scrivere il guscio verificare nell'SDK `scrollable` e
    `trailing`. Se non regge 150 % in 1280×720, dirlo all'utente (DFE-51).
  - Il README del backend (D7-70) dice ancora «prima del login vale l'ultimo valore della postazione»: da riportare
    nelle Specifiche (RNF-13) come suggerimento; l'utente decide se allinearlo nel backend.
  - Il gestionale non si può provare a mano in questa chat: vale DFE-44 (test di widget a 150 %, rilettura dell'Advisor).
  - **Fatto** (18/12/2026): `lib/core/scala/` (livelli, repository, servizio, scorciatoie, selettore),
    `lib/core/navigazione/`, `lib/core/tema/` (`colori.dart`, `tema.dart`), `app.dart`, barra con spazio `finale`,
    `servizio_accesso.dart` (invio in sospeso prima dell'uscita), `Postazione` senza scala. 304 test (prima 231);
    a 150 % in 1280×720 il `NavigationRail` regge senza overflow per tutti i ruoli (rischio di DFE-51 chiuso).
  - Rilettura dell'Advisor: corretti (a) la chiusura della finestra, dove un PUT lento poteva mangiare i 3 s e
    saltare `POST /accesso/uscita` (ora al PUT al massimo metà del tempo, il resto all'uscita) e (b) «Esci» con un
    invio già in volo (si aspetta il primo e poi parte il valore finale, mai due PUT insieme). Prove aggiunte per
    entrambi, per il focus e lo stato dei campi al cambio di scala, e per il contrasto dell'avviso.
  - Focus del selettore: quando un passo porta a un estremo (150 % o 85 %) il pulsante si spegne e il focus passa
    all'altro (confermato dall'utente il 18/12/2026, con prova). 305 test.
  - **Limiti noti** (non corretti, nessuna decisione confermata li copre):
    2. I tentativi di salvataggio leggono il token dal `ClientApi` al momento dell'invio; il controllo del token del
       servizio restringe il rischio ma non lo chiude del tutto. Chiuderlo vuole un parametro nel `ClientApi`.
    3. Se il collegamento torna mentre i tre tentativi sono ancora in corso, il ritento «al ritorno del collegamento»
       non parte finché la sessione dura (parte alla prossima modifica).
  - Prove di DFE-53 non scritte: «una nuova `avvia` con lo stesso utente» (il giro è provato nella stessa app) e il
    salvataggio di una sessione vecchia già in volo o in pausa tra due tentativi (coperto solo il timer in attesa).
  - `PUT /accesso/scala-testo` è provato contro il backend vero in P7-bis (`test_integrazione/casi/accesso.dart`:
    login → cambio → nuovo login → valore ricevuto).

### P9 – Utenze
- Stato: Fatto (28/12/2026: prova a mano superata; correzioni DFE-73 … DFE-76 nel passo P10-ter)
- Specifiche: 7.7, 7.8; README del backend, branch `feature/fase_7` («Indirizzi»: `/utenti`; «Scritture»;
  «Per chi amministra»); contratto letto in `src/fratres/api/rotte/utenti.py`
- Cosa: pagina Utenze nel guscio di P8 (DFE-54: elenco, ricerca, stato, finestra «Utenza»); azioni per ruolo e
  stato (DFE-55, `azioniConsentite`); creazione e modifica (DFE-56); letture, scritture e conflitti con
  `ServizioScrittura` (DFE-57); conferme, disattivazione, reimpostazione, riattivazione e `LAVORO_IN_SOSPESO`
  (DFE-58); codice di primo accesso mostrato una volta e mai ritentato (DFE-59). `RepositoryUtenze` e
  `RepositoryUtenzeApi` (DFE-27). Sostituisce il segnaposto di `/utenze`.
- File: `lib/features/utenze/` (`dati/`, `dominio/`, `interfaccia/`), `lib/app.dart` (rotta), `test/features/utenze/`.
- Fatto quando: le prove di DFE-60 passano; `verifica` passa; rilettura dell'Advisor (Opus); prova a mano su
  Windows (DFE-44): il passo non è «Fatto» finché l'utente non ne riporta l'esito.
- Note per riprendere:
  - Contratto: `GET /utenti` → lista `{id, nome, cognome, nome_utente, ruolo, attivo, deve_impostare_password,
    bloccato_fino_a, versione}`; `POST /utenti` (201, `{nome, cognome, ruolo}`); `PATCH /utenti/{id}` (solo campi
    cambiati, `versione`); `POST …/disattivazione` e `…/reimpostazione-password` (corpo con `versione` e
    `conferma_lavoro_in_sospeso`); `POST …/riattivazione` (`versione`); `POST …/codice-primo-accesso` (senza
    `X-Operazione`, risposta con `codice_primo_accesso`). Tutte le altre scritture: `X-Operazione`, `ora_modifica`.
  - L'utente di sistema non compare mai nell'elenco. Il nome utente lo calcola il Server.
  - Il codice non va in provider, log, `print` né errori; test solo con valori sintetici.
  - **Fatto** (18/12/2026): `lib/features/utenze/` con `dominio/` (`Utenza` e stato, `azioniConsentite`,
    `ruoliAssegnabili`, `controllaNomeUtenza`, `CodicePrimoAccesso` che non stampa mai il valore), `dati/`
    (`RepositoryUtenze` e `RepositoryUtenzeApi`, `ElencoUtenze` con `StatoElenco`, `InvioScrittura`: tiene
    l'`Operazione` finché l'esito è incerto o il Server chiede conferma, la scarta dopo un errore chiaro) e
    `interfaccia/` (pagina con elenco, ricerca e interruttore; finestre «Utenza», creazione/modifica, conferma, codice;
    `FinestraProtetta` chiude le finestre se la sessione finisce). Rotta `/utenze` in `lib/app.dart`; il segnaposto resta
    per `/registro` e `/dispositivi`. Prove: 88 test nuovi in `test/features/utenze/` (DFE-60), tutta la verifica passa
    (393 test, nessuna segnalazione).
  - **Scelte di dettaglio** non scritte nelle decisioni (nel segno di DFE-54 … DFE-59): campi bloccati dopo un esito
    incerto o un `LAVORO_IN_SOSPESO` (cambiare i dati con la stessa operazione sarebbe sbagliato); dopo un errore chiaro
    del Server i dati si correggono e parte un'operazione nuova; dopo «Annulla» da una finestra si torna all'elenco, non
    alla finestra «Utenza»; «Procedi comunque» e «Riprova» sono lo stesso pulsante in due momenti; le disattivazioni e le
    reimpostazioni mandano sempre `conferma_lavoro_in_sospeso` (false al primo invio); il codice si genera appena si apre
    la finestra (offerta, o «Genera codice» nella finestra «Utenza»).
  - **Contratto verificato** sul README e su `utenti.py` del backend (`feature/fase_7`, `0d85ef9`, 18/12/2026): la
    risposta di `POST /utenti` è solo `{id, versione}` (il nome utente si ricava dall'elenco riletto: già così);
    `codice-primo-accesso` non vuole corpo e fa salire la `versione` (il client rilegge); `riattivazione` non ha
    `conferma_lavoro_in_sospeso` (l'invio la rifiuterebbe: già così); `dettagli` di `LAVORO_IN_SOSPESO` è un elenco
    (corretto il 27/12/2026) con, per ogni PC,
    `dispositivo` (nome), `operazioni` (intero o `null` se non si sa) e `silenzioso` (nessun battito da più di 5 minuti);
    un errore annulla la transazione, anche la prenotazione dell'UUID, quindi un'operazione rifiutata si può rimandare con
    la stessa `X-Operazione`; il README ritenta con la stessa operazione anche dopo un 503 o un 5xx. Codici del codice di
    primo accesso: 409 `UTENZA_DISATTIVATA` e `PASSWORD_GIA_IMPOSTATA`.
  - **Rilettura dell'Advisor (Opus)**, corretto: «Riprova» dopo «Procedi comunque» ripete la conferma con la stessa
    operazione; Esc e clic fuori non chiudono una finestra di scrittura durante l'invio né con un'operazione aperta;
    chiudendo dopo un esito incerto l'elenco si rilegge con «Non so se l'operazione è stata registrata: controlla
    l'elenco» (niente doppioni); `FinestraProtetta` chiude anche una finestra aperta a sessione già finita e la pagina non
    ne apre dopo un 401 nella rilettura; «Procedi comunque» non compare per la riattivazione; i messaggi della pagina si
    azzerano a ogni nuova scrittura.
  - **Decisioni confermate dopo la rilettura (18/12/2026) e applicate**: (1) un 5xx tiene l'operazione e dice «Non so
    se…», come il README del backend per la coda; per il codice (DFE-59) un 5xx dice «Non so se il codice è stato
    generato»; (2) la conferma di `LAVORO_IN_SOSPESO` mostra anche `silenzioso` («Il PC non si collega da più di 5 minuti:
    potrebbe avere lavoro non inviato»); (3) alla chiusura della finestra del codice gli appunti si svuotano se contengono
    ancora il codice copiato (DFE-59); (4) il ruolo di una nuova utenza non ha un valore iniziale e va scelto (DFE-56);
    (5) `RiquadroMessaggio` sta in `lib/core/interfaccia/` (DFE-9, `CLAUDE.md` aggiornato); (6) DFE-42: con una scrittura
    in volo (`ScrittureInCorso` in `core/api/`, contate da `ServizioScrittura` e dalla richiesta del codice) la «X» e «Esci»
    chiedono «C'è un'operazione in corso: chiudere comunque?» (`conferma_chiusura.dart`); «Resta» annulla. Dalle finestre di
    scrittura «Esci» non è raggiungibile (la finestra è modale): la domanda serve soprattutto alla «X».
  - **Da vedere alla prova a mano**: tabella a 150 % (colonne e a capo dei testi), Tab sulla riga e Invio, Esc nella
    finestra del codice, «Copia» negli appunti di Windows, spaziatura e carattere del codice (`Consolas`).
  - Non provato: due PC che modificano la stessa utenza (solo con il Server finto); finestra del codice con la chiusura
    della finestra dell'app (la «X» a codice aperto: il codice si perde, come previsto).

### P10 – Dispositivi
- Stato: Fatto (28/12/2026: prova a mano superata; il grigio dei revocati si corregge in P10-ter, DFE-76)
- Specifiche: 7.5, 7.7; README del backend (`/dispositivi`)
- Cosa: prima si spostano in `lib/core/` le parti di P9 comuni (DFE-64); poi la pagina Dispositivi, solo AMM
  (DFE-61), con le azioni (DFE-62), conferme, `LAVORO_IN_SOSPESO`, avvisi e conflitti (DFE-63). Sostituisce il
  segnaposto di `/dispositivi`. «Modifiche nel registro» (DFE-67) arriva con P10-bis.
- File: `lib/core/api/`, `lib/core/interfaccia/`, `lib/features/dispositivi/`, `lib/features/utenze/` (solo per
  DFE-64), `lib/app.dart` (rotta), `test/…`.
- Fatto quando: le prove di DFE-68 sui dispositivi passano (azioni per stato e PC in uso, conferme,
  `OPERAZIONE_SU_PC_IN_USO`, `LAVORO_IN_SOSPESO`, avvisi, L1 senza Dispositivi, 150 %) e quelle di P9 restano
  verdi; `verifica` passa; rilettura dell'Advisor (Opus); prova a mano (DFE-44).
- Note per riprendere (27/12/2026):
  - Contratto: indirizzi e codici sono nel README; i campi della risposta di `GET /dispositivi` e i corpi delle
    scritture stanno nei modelli di `/api/v1/docs` (letti in `dispositivi.py`).
  - PC: `id, nome, sede, registrato_da, registrato_il, ultimo_uso_il, revocato_il, versione`. `PATCH` con solo `nome` o
    `sede` (più `conferma_lavoro_in_sospeso`); `revoca` con `conferma_lavoro_in_sospeso`; `riammissione` solo
    `versione` e `ora_modifica`. Il nome cambiato dall'amministratore non viene sovrascritto dai login successivi.
  - **Fatto** (27/12/2026): in `lib/core/` ci sono `InvioScrittura` (`api/`; messaggio e codici di conflitto li passa la
    funzione), `FinestraProtetta`, `FinestraConfermaScrittura`, `Azione`, `DatoFinestra`, `PulsanteAzione` e le date in
    `gg/mm/aaaa` (`interfaccia/`). `lib/features/dispositivi/` ha `dominio/pc.dart`, `dati/` (repository ed elenco) e
    `interfaccia/` (pagina, finestre «PC», rinomina e conferma). Rotta `/dispositivi` in `lib/app.dart`; il segnaposto
    resta per `/registro`.
  - **Scelte di dettaglio** non scritte nelle decisioni (nel segno di DFE-61 … DFE-63): con un avviso del Server si
    mostra solo l'avviso, senza «PC revocato.»; `PC_REVOCATO` chiude la finestra solo per i PC;
    `OPERAZIONE_SU_PC_IN_USO` resta nella finestra con il messaggio del Server; «Rinomina» si può anche su un PC
    revocato; «Annotato da» vuoto si mostra con «—»; dopo «Annulla» si torna all'elenco, come in P9.
  - **Rilettura con Opus**, corretto un errore nato in P9: i `dettagli` di `LAVORO_IN_SOSPESO` sono un elenco (un PC per
    voce), il client leggeva un oggetto e con il Server vero non mostrava mai PC, operazioni e silenzio. Valeva per
    disattivazione, reimpostazione, revoca e «sede» tolta. Le prove del Server finto ora usano l'elenco. Aggiunte le
    prove di «Procedi comunque» sulla revoca, di Invio sulla riga e del grigio dei revocati.

### P10-bis – Registro delle modifiche
- Stato: Fatto (28/12/2026)
- Specifiche: 7.5, 7.8; README del backend («Registro»)
- Cosa: pagina Registro, per L1 e AMM: elenco e pagine (DFE-65), dettaglio di una voce (DFE-66), filtri e
  «Modifiche nel registro» nelle finestre «PC» e «Utenza» (DFE-67); «+» del fuso scritto `%2B`. Sostituisce il
  segnaposto di `/registro`.
- File: `lib/features/registro/`, `lib/features/dispositivi/`, `lib/features/utenze/` (pulsante), `lib/app.dart`,
  `test/…`.
- Fatto quando: le prove di DFE-68 sul registro passano (paginazione, filtri, cambio di ora legale, L2 e L3 senza
  accesso, valori «riservato» come arrivano, 150 %); `verifica` passa; rilettura dell'Advisor (Opus); prova a mano
  (DFE-44).
- Note per riprendere (27/12/2026):
  - La tendina «Operazione» usa i 12 valori del README del backend (`dominio/operazioni_registro.dart`, aggiunta il
    28/12/2026); la tendina «Tabella» usa i nomi di Specifiche 5.1 … 5.7. Cambiando tabella o con «Modifiche di questa
    riga» vale la regola dei filtri per riga: la seconda azzera anche l'operazione.
  - I campi della risposta di `GET /registro` stanno nei modelli di `/api/v1/docs` (letti in `registro.py`).
  - Voce di registro: `id, tabella, id_riga, operazione, valori_prima, valori_dopo, versione, ora_modifica, utente_id,
    dispositivo_id, data_ora, autore {id, nome, cognome, nome_utente}, nome_dispositivo`; molti possono essere `null`.
  - **Fatto** (27/12/2026): `lib/features/registro/` con `dominio/` (voce e confronto dei campi, filtri, nomi delle
    tabelle), `dati/` (repository; elenco a pagine, con i filtri di apertura come chiave del provider) e
    `interfaccia/` (pagina e dettaglio). `percorsoRegistroRiga` in `core/navigazione/` porta da «PC» e «Utenza» a
    `/registro?tabella=…&id_riga=…`. Tolta `PaginaInPreparazione`.
  - **Scelte di dettaglio** non scritte nelle decisioni (nel segno di DFE-65 … DFE-67): la tendina «Tabella» è in ordine
    alfabetico, senza le tabelle tecniche (registro, cancellazioni, sessioni, operazioni applicate, contatori, code),
    e una tabella sconosciuta arrivata da una voce si aggiunge da sé; «Modifiche di questa riga» azzera gli altri
    filtri; cambiare tabella toglie il filtro per riga; togliere il segno della riga lascia la tabella e scarta le
    scelte non ancora applicate; con «Al» prima di «Dal» «Filtra» è spento; il calendario parte da oggi; un filtro
    nuovo svuota subito l'elenco. Gli autori si leggono da `GET /utenti` con un modello proprio: l'utente di sistema
    non è in quell'elenco, quindi compare come autore ma non si può scegliere nel filtro.
  - La rilettura è dell'advisor della sessione, non di un agente Opus: nessun punto bloccante.

### P10-ter – Correzioni dopo le prove a mano
- Stato: Fatto (28/12/2026)
- Specifiche: 7.8, RNF-15
- Cosa: le correzioni confermate, ciascuna con il suo test; prima o dopo P11 lo decide l'utente.
- Fatto quando: `.\scripts\verifica.ps1` passa e l'utente riporta la prova a mano dei punti corretti.
- Note per riprendere:
  - DFE-73: `finestra_modulo.dart`, errori solo dopo un «Crea utenza» o «Salva» non valido. «Rinomina» del PC
    non è cambiata.
  - DFE-74: canale `fratres_manager/appunti_riservati` (`lib/features/utenze/dati/appunti_riservati.dart`,
    `windows/runner/appunti_riservati.cpp`). I test usano un canale finto: il C++ è solo compilato
    (`flutter build windows --debug`), l'effetto su Win+V si vede con la prova a mano. Se la copia non riesce
    la finestra lo dice e non ripiega sugli appunti di Flutter.
  - DFE-75: `messaggioUtenzaCambiata` (informazione, scrittura riuscita); `messaggioUtenzaModificata` resta per i
    conflitti in cui non è stato scritto niente. I PC non sono cambiati.
  - DFE-76: `coloreRigaSpenta` in `colori.dart`, schiarito dopo la prova: il valore finale è stato riguardato a mano in P11 (28/12/2026).
  - Le prove nuove non sono state viste fallire prima della correzione (comando rifiutato dall'hook).

### P11 – Chiusura della fase
- Stato: Fatto (28/12/2026)
- Specifiche: righe del backend citate dai passi
- Cosa: `README.md` del client (come si installa, si configura e si avvia, che cosa fa), prova a
  mano completa contro il backend locale (elenco dei passaggi nel README, uno per funzione e per
  ruolo), piano e tabella delle fasi allineati, **Richieste al backend** riportate all'utente.
- File: `README.md`, `docs/piani/`.
- Fatto quando: le «Prove a mano in sospeso» sono tutte fatte; `.\scripts\verifica.ps1`, eseguita da Claude, passa, passa anche
  `.\scripts\integrazione.ps1` e l'utente riporta la prova a mano completata; merge in `develop` proposto.
- Note per riprendere (28/12/2026):
  - Fatto: `README.md` (funzioni per ruolo, sviluppo, configurazione, installazione, prova a mano in 25 passaggi);
    `verifica`, `integrazione` e `flutter build windows --release` riescono. La compilazione release produce
    `fratres_manager.exe`, `flutter_windows.dll` e `data\`; sul PC serve il Visual C++ Redistributable x64 (documentazione
    Flutter), non provato su un PC senza Visual Studio.
  - **Prova a mano**: al posto di quella completa del `README.md` l'utente ha accettato un **giro breve**
    (28/12/2026), perché il resto era già provato nella stessa giornata: schermata di errore senza `config.json`,
    accesso col file, appunti del codice, grigio schiarito. Tutto superato sull'eseguibile release.
  - **Specifiche controllate** (28/12/2026): la scala del testo c'è (D-493, che sostituisce D-474) ma in RNF-13 e in
    D-493 dice ancora che prima del login e senza rete vale il valore della postazione, contro DFE-45; «mostra
    password» (DFE-43) non compare né in 7.8 né in RNF-15. **Aggiunti come suggerimenti e accettati** (28/12/2026): D-503 (scala del testo, con il
    testo di RNF-13) e D-504 («Mostra password», con un punto in 7.8).
  - Non decisi, da riprendere con l'installazione sul Server: HTTPS con certificato interno (oggi il client funziona solo
    sul computer dell'API), programma di installazione, cartella, aggiornamenti.
  - Rimasti come generati da `flutter create`: `description` in `pubspec.yaml`; nome del prodotto, produttore e titolo
    in `windows/runner/`: per scelta dell'utente (28/12/2026) restano così, si definiscono con
    l'associazione tra le ultime cose.

## Prove a mano in sospeso
Da fare in un'unica sessione al PC Windows, con `flutter run -d windows` contro il backend locale e
un'utenza sintetica creata dal comando di amministrazione (DFE-44). L'utente descrive l'esito.

| Passo | Prova | Stato |
|---|---|---|
| P6 (facoltativa, DFE-35) | Spegnere il backend locale: compare la copertura con il motivo e «Riprova ora»; riaccenderlo: sparisce e si riprende da dove si era | Fatta il 28/12/2026: superata |
| P7 | Login, credenziali errate (messaggio, nome rimasto, password svuotata, fuoco sulla password), «mostra password», blocco dell'utenza dopo troppi tentativi | Fatta il 28/12/2026: superata |
| P7 | Primo accesso: nome utente e codice nel login, scelta della password (due password diverse, password debole), ingresso senza secondo login, «Indietro» | Fatta il 28/12/2026: superata |
| P7 | «Esci» e ritorno al login; chiusura con la «X» e con Alt+F4: il Server registra l'uscita (DFE-42); chiusura con il Server spento | Fatta il 28/12/2026: superata |
| P7 | «X» durante un salvataggio con il backend **bloccato** e non spento (Monitoraggio risorse → «Sospendi processo» sul Python del backend): premere «Conferma» su una modifica, aspettare la copertura, premere la «X»: la finestra si chiude subito (DFE-69). Riprendere poi il processo | Fatta il 28/12/2026: superata |
| P7 | Collegamento interrotto sulla schermata di login e ritorno: il fuoco va al nome utente; Tab e Invio (Invio sul nome utente passa alla password: confermare se va bene) | Fatta il 28/12/2026: superata (Invio va bene; il cursore al nome utente rispetta DFE-43) |
| P7 | Disattivare l'utenza da un altro accesso mentre l'utente lavora: al primo errore torna al login con «La sessione è terminata: …» | Fatta il 28/12/2026: superata; sull'altra finestra l'avviso «modificata da un altro operatore» (DFE-75) |
| P8 | Ctrl +, Ctrl −, Ctrl 0 (DFE-48) sulla tastiera italiana, su un'americana se c'è e sul tastierino numerico; anche con la copertura «Non collegato» attiva; Ctrl+AltGr non scatta; Tab e Invio al login nel guscio nuovo | Fatta il 28/12/2026: superata |
| P8 | Pulsanti A− e A+ con il mouse (anche sotto la copertura); aspetto del tema (colori, densità) e nessun testo tagliato a 150 % su ogni schermata e per ogni ruolo | Fatta il 28/12/2026: superata |
| P8 | Con il backend locale su `develop`: cambiare la scala, uscire, rientrare e ritrovarla; un altro utente non la vede; «Esci» riporta a 100 %; con il backend spento compare l'avviso nella barra e sparisce al ritorno | Fatta il 28/12/2026: superata |
| P9 | Con il backend locale su `develop`: creare un'utenza (il nome utente lo sceglie il Server), generare il codice, primo accesso da un'altra finestra o PC, disattivare, riattivare, reimpostare la password (conferme con le conseguenze scritte) | Fatta il 28/12/2026: superata; i campi diventano rossi al primo carattere (DFE-73) |
| P9 | Pagina Utenze: ricerca, interruttore «Mostra le disattivate», tabella a 150 % (nomi lunghi), Tab su una riga e Invio, Esc e clic fuori dalla finestra del codice (non si chiude), «Copia» e incolla in un altro programma, aspetto del codice | Fatta il 28/12/2026: superata |
| P9 | Appunti di Windows: dopo «Copia» e «Ho consegnato il codice» il codice non si incolla più; la «X» con una scrittura in corso (backend lento) chiede «C'è un'operazione in corso» e «Resta» annulla; se intanto il salvataggio finisce, si chiudono la sua finestra e la domanda, l'app resta aperta, si vede l'esito e per chiudere si preme di nuovo la «X» (DFE-70, DFE-71) | Fatta il 28/12/2026: Ctrl+V non incolla, ma il codice resta in Win+V (DFE-74); la «X» funziona e dopo «Chiudi comunque» il salvataggio già inviato si completa, come previsto |
| P9 | Conflitto tra due PC (stessa utenza modificata da due operatori: avviso e elenco riletto) e «Riprova» con il backend spento a metà di una modifica | Fatta il 28/12/2026: superata |
| P10 | Pagina Dispositivi come amministratore di sistema: il PC che si usa è «(questo PC)» con «Revoca» spenta; rinominarlo, mettergli e togliergli «sede» (conferme), uscire e rientrare: il nome resta; L1, L2 e L3 non vedono la voce | Fatta il 28/12/2026: superata |
| P10 | Con un secondo PC (o un secondo account Windows): revocarlo mentre lavora (torna al login e non rientra), riammetterlo (rientra, senza «sede»); revocare da due finestre lo stesso PC («Questo PC è già revocato.») | Fatta il 28/12/2026: superata |
| P10 | Lavoro in sospeso. Il client non manda ancora il battito (arriva col lavoro senza rete): da `/api/v1/docs`, con un accesso fatto con un altro `X-Dispositivo`, mettere «sede» a quel PC dal gestionale e mandare `PUT /dispositivi/mio/coda` con `in_attesa` 2; poi revocarlo o togliergli «sede»: la conferma mostra nome del PC e operazioni (dopo 5 minuti senza battiti anche la nota sul silenzio) e «Procedi comunque» riesce | Fatta il 28/12/2026: superata, compresa la nota sul silenzio |
| P10 | Aspetto a 150 % (nomi lunghi, revocati in grigio), Tab su una riga e Invio, «Aggiorna», errore con il backend spento senza che l'elenco si svuoti | Fatta il 28/12/2026: superata, ma il grigio dei revocati non si distingue (DFE-76) |
| P10-bis | Pagina Registro come L1 e amministratore: elenco, «Carica precedenti» con più di 50 voci vere, filtri per autore, tabella, operazione e giorni (anche «Al» uguale a oggi), «Azzera» e «Aggiorna» | Fatta il 28/12/2026: superata |
| P10-bis | Dettaglio di una modifica, di un accesso e di un «Conflitto» (due finestre sulla stessa utenza); «Modifiche di questa riga»; «Modifiche nel registro» da «PC» e da «Utenza», anche come L1; dal menu «Registro» si torna all'elenco intero | Fatta il 28/12/2026: superata |
| P10-bis | Aspetto a 150 % (tendine aperte: i nomi lunghi finiscono con i puntini, segno della riga, calendario), Tab su una riga e Invio, backend spento durante «Carica precedenti» | Fatta il 28/12/2026: superata |
| P10-ter | Appunti (DFE-74), con la cronologia di Windows attiva e svuotata: dopo «Copia» Ctrl+V incolla il codice e Win+V non lo mostra; dopo «Ho consegnato il codice» Ctrl+V non incolla e in Win+V non c'è una casella vuota | Fatta il 28/12/2026: superata |
| P10-ter | «Nuova utenza» e «Modifica»: nessun campo rosso prima di «Crea utenza» o «Salva»; dopo, l'errore sparisce correggendo (DFE-73) | Fatta il 28/12/2026: superata |
| P10-ter | Con l'elenco già letto, sbagliare una volta la password di un'utenza da un'altra finestra e disattivarla senza «Aggiorna»: l'avviso è un'informazione, non un errore (DFE-75) | Fatta il 28/12/2026: superata |
| P10-ter | PC revocati e utenze disattivate in un grigio che si distingue dalle altre righe (DFE-76) | Fatta il 28/12/2026: superata; grigio poi schiarito, riprovato in P11 |
| P11 | Prova del `README.md` del client («Prova a mano completa») con la compilazione release (righe 1 e 2) e il grigio schiarito di DFE-76; ridotta a un giro breve per scelta dell'utente | Fatta il 28/12/2026: superata |

## Richieste al backend
Non si modificano file del backend da questo piano: l'utente decide se e dove portarle.

| # | Cosa manca o non va | Perché serve al client | Stato |
|---|---|---|---|
| R-1 | Nessun indirizzo scrive `utente.scala_testo` (il login lo restituisce; la modifica delle utenze lo esclude, D2-28). È già previsto: RF-21 è in fase 7 del backend (D3-1, D3-4) | Le Specifiche vogliono la scala come preferenza dell'utente, valida su ogni postazione; senza l'indirizzo la scala resta della postazione. L'utente decide se anticiparlo in una fase del backend prima della 7 | **Risolta** (`PUT /accesso/scala-testo`, D7-12), nel README del backend su `develop` (28/12/2026); il client la usa in P8 (DFE-45, DFE-46) |
| R-2 | Manca un comando per le prove di integrazione del client, che: (a) riporti pulito un database di prova dedicato e rifiuti ogni altro nome (`fratres_dev`, `fratres_test` e `*_prova` esclusi); (b) crei il primo amministratore e stampi nome utente e codice di primo accesso in JSON; (c) crei una sede sintetica se lo schema non la contiene (serve da FE-3: l'API non crea centri); (d) avvii l'API su una porta dedicata (8001) con quel database. Indirizzo e password del database restano nel `.env` del backend; comando documentato nel README | Provare in automatico client e backend (DFE-18) senza dipendere dall'interno del backend e senza che il client gestisca credenziali del database | **Risolta**: `python -m fratres.prove_client prepara` e `avvia`, nel README del backend («Prove di integrazione del client», letto il 27/12/2026 sul checkout `feature/backup`); per `avvia` si usa il Python di `.venv`, non `uv run` |
| R-3 | Il README non elenca i valori di `registro_modifiche.operazione` (nelle risposte è testo libero; le Specifiche ne nominano solo alcuni) | Senza l'elenco il client non può offrire la tendina del filtro né etichette in italiano (DFE-67) | **Risolta**: i 12 valori sono nel README del backend, «Registro» (letto il 28/12/2026) |
| R-4 | Il README del backend, «Dimensione del testo», dice ancora che prima del login vale l'ultimo valore della postazione e che una scelta senza rete si tiene sulla postazione | Il client fa diversamente per decisione confermata (DFE-45): il testo del contratto va allineato | **Risolta** (28/12/2026): Specifiche (RNF-13, D-503) e README del backend allineati. Resta per FE-5: che scala vede chi entra senza rete (la credenziale offline non la porta) |

## Diario
| Data | Passo | Esito | Commit proposto |
|---|---|---|---|
| 04/12/2026 | — | Piano scritto: metodo adattato al vincolo «Claude non lancia flutter/dart/git», fasi del client agganciate al contratto del backend, FE-1 con DFE-1 … DFE-17 in proposta e passi P1 … P11. Nessun progetto Flutter, nessun codice. Verifica non eseguita (solo documentazione) | `docs(piani): aggiunge il piano di avvio del client Flutter` |
| 14/12/2026 | — | Creato `CLAUDE.md` del client (anticipato da P3). README dei piani: comandi allineati al `CLAUDE.md` globale, quattro voci per le decisioni da confermare, riporto nel registro D-nn. Allineati ai nuovi comandi la premessa delle Decisioni, DFE-12 (nuova alternativa, ancora Proposta), P2, P3 e P11. Nessun codice | `docs: aggiunge le istruzioni di progetto e allinea i piani ai comandi consentiti` |
| 14/12/2026 | P1 | Confermate DFE-1 … DFE-17; branch `feature/fase_1`. Riportate le novità del README del backend. DFE-18 (prove di integrazione) in proposta. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni di avvio di FE-1 e propone le prove di integrazione` |
| 14/12/2026 | P1 | Confermata DFE-18 (prove automatiche) e riportata la deroga di DFE-14 come D-474; un solo account Windows per PC (DFE-8); `master` e `develop` esistono (DFE-13). Aggiunti P7-bis e R-2. Il ruolo del backend non può creare database: `fratres_fe_test` lo crea l'utente una volta. Nessun codice | `docs(piani): conferma le decisioni di FE-1 e pianifica le prove di integrazione automatiche` |
| 14/12/2026 | P1 | Confermata DFE-19 (predisposizione per Android): aggiornati P4 e P8. Nessun codice | `docs(piani): aggiunge la predisposizione per Android ai passi della fase 1` |
| 14/12/2026 | P2 | Progetto creato con il comando di DFE-2 (Flutter 3.50.3), tolti test e codice dimostrativi; `dart format` e `flutter analyze` passano. Completato Visual Studio (C++ e Windows 10 SDK): `flutter doctor` pulito su Windows, `flutter build windows --debug` riesce e l'utente conferma che `flutter run -d windows` apre la finestra | `chore: crea il progetto Flutter del client per Windows` |
| 14/12/2026 | P3 | Aggiunti `flutter_riverpod` 3.5.0, `go_router` 18.2.0, `dio` 5.11.1, `intl` 0.20.3 e `flutter_localizations` (`flutter_lints` 6 c'era già); controlli di tipo severi; cartelle di DFE-9 con un segnaposto ciascuna; test di avvio; `scripts\verifica.ps1`; `CLAUDE.md` completato; tolto `cupertino_icons` (non usato). Verifica passata | `chore: aggiunge pacchetti, regole di analisi, struttura e script di verifica` |
| 14/12/2026 | P4 | Confermate DFE-20 … DFE-24. `config.json` e `postazione.json` letti e scritti tramite `AmbientePostazione` (Windows); aggiunto `uuid`. Verifica passata (51 test); nessuna prova a mano, l'app in esecuzione non cambia | `feat(configurazione): aggiunge configurazione e dati della postazione` |
| 16/12/2026 | P5 | Confermate DFE-25 … DFE-31. Client `dio` con intestazioni e busta degli errori (`ErroreServer`, `ErroreRete`, `ErroreRispostaNonValida`), `ServizioScrittura` con `Operazione` riusata nei ritentativi, formattatore delle date con offset, `tokenSessioneProvider`, ritento di Riverpod disattivato, avvio che legge configurazione e postazione (`lib/avvio.dart`). Tolto il segnaposto `lib/core/api/api.dart`. Verifica passata (105 test); nessuna prova a mano: l'app in esecuzione mostra ancora la finestra provvisoria | `feat(api): aggiunge il livello API, gli errori e il servizio di scrittura` |
| 16/12/2026 | P6 | Analizzate e confermate DFE-32 … DFE-35 (che cosa è «non collegato», avvio in verifica, copertura, indicatore e uso prima di P8); riletto `GET /stato` nel backend (200 con `database: "ok"` oppure 503 `DATABASE_NON_RAGGIUNGIBILE`). P6 riscritto con le regole e le note per riprendere. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni di P6 sull'indicatore di connessione` |
| 16/12/2026 | P6 | Aggiunte DFE-36 (terzo testo per le risposte inattese) e DFE-37 (chiusa: `GET /stato` non controlla il dispositivo, letto nel backend). Servizio di connessione, barra e copertura in `lib/core/connessione/`, collegati al guscio provvisorio; `avvia` accetta `sostituzioni` per i test; `ServerFinto` con `Attende` e `accoda`. Verifica passata (136 test, fatta con i comandi di `scripts/verifica.ps1` perché qui non c'è PowerShell); prova a mano facoltativa non ancora fatta | `feat(connessione): aggiunge indicatore di collegamento e copertura` |
| 18/12/2026 | P7 | Letti README del backend («Autenticazione», «Errori»), `accesso.py` e Specifiche 7.8; parere dell'Advisor (Opus) sulla bozza. Confermate DFE-38 … DFE-43 (router in P7, sessione con correzione del 401 tardivo, primo accesso, uscita con token esplicito, chiusura della finestra e suoi limiti, modulo con «mostra password»). P7 riscritto con criteri e note per riprendere; P8 allineato. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni di P7 sull'accesso` |
| 18/12/2026 | P7 | Router e guscio in `lib/app.dart` (DFE-38); sessione e correzione di `ClientApi` (token usato dalla richiesta, `tokenEsplicito`; DFE-39); login, primo accesso, «mostra password» e messaggi (DFE-40, DFE-43); uscita (DFE-41); uscita alla chiusura della finestra (DFE-42). Verifica passata con i comandi di `scripts/verifica.ps1` (qui non c'è PowerShell): 231 test, nessuna segnalazione. Rilettura dell'Advisor (Opus) e correzioni: uscita condivisa solo se non si è rientrati, fuoco alla nuova password, password nascosta a ogni invio, percorsi sconosciuti, riquadro d'errore non selezionabile. Prova a mano su Windows ancora da fare; P7 resta «In corso» | `feat(accesso): aggiunge login, primo accesso, uscita e protezione delle pagine` |
| 18/12/2026 | P7 | Commit del codice di P7 (`69f902c`). Confermata DFE-44: lavoro da remoto, prove a mano rinviate (tabella «Prove a mano in sospeso»), si prosegue con P8, P9 e P10; P7 resta «In corso». Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): rinvia le prove a mano e prepara P8` |
| 18/12/2026 | P8 | `git fetch` e allineamento di `feature/fase_1` (P5 … P7). Letto il contratto del backend su `feature/fase_7` (`PUT /accesso/scala-testo`) e le Specifiche (RNF-13, 7.7); parere dell'Advisor (Opus) sulla bozza. Confermate DFE-45 … DFE-53 (scala dell'utente salvata sul Server, applicazione, scorciatoie, selettore, voci di menu con L2, guscio e rotte, tema con colori in un solo file, prove); DFE-14 superata, R-1 risolta nel branch del backend. P8 riscritto con criteri e note per riprendere. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni di P8 su scala, menu e tema` |
| 18/12/2026 | P8 | Codice di P8 (DFE-45 … DFE-52): scala dell'utente con salvataggio sul Server, scorciatoie e selettore, guscio con menu per ruolo, tema e colori in `colori.dart`, `Postazione` senza scala; cartella `navigazione/` (DFE-9 e `CLAUDE.md` aggiornati). Prove di DFE-53 (304 test), verifica passata; rilettura dell'Advisor (Opus): corretti la chiusura della finestra con PUT lento e «Esci» con un invio in volo, tre limiti noti in nota di P8. Prova a mano su Windows in sospeso (DFE-44) | proposto in chat |
| 18/12/2026 | P9 | Letti il contratto di `/utenti` nel backend (`feature/fase_7`) e le Specifiche 7.8. Confermate DFE-54 … DFE-60 (pagina e stato, azioni per ruolo, creazione e modifica, letture e conflitti, conferme e `LAVORO_IN_SOSPESO`, codice di primo accesso, prove). Nessun codice | `docs(piani): conferma le decisioni di P9 sulle utenze` |
| 18/12/2026 | P9 | `git fetch`: nessun aggiornamento (arriva solo `origin/develop`, indietro rispetto al branch). Codice di P9 (DFE-54 … DFE-60): pagina Utenze, finestre di dettaglio, creazione/modifica, conferme, codice di primo accesso; `InvioScrittura` per operazione, «Riprova» e `LAVORO_IN_SOSPESO`. Prove (88 test nuovi), verifica passata con i comandi di `scripts/verifica.ps1` (qui non c'è PowerShell): 393 test, nessuna segnalazione. Rilettura dell'Advisor (Opus) e correzioni; collegato il repository del backend (`feature/fase_7`) e riletto il contratto di `/utenti`; confermate e applicate sei decisioni (5xx incerto, `silenzioso`, appunti, ruolo obbligatorio, `RiquadroMessaggio` in `core`, conferma alla chiusura con scrittura in corso). Prova a mano su Windows in sospeso (DFE-44) | `feat(utenze): aggiunge la gestione delle utenze` |
| 27/12/2026 | P10 | Controllati i blocchi: nessuno. `scripts\verifica.ps1` passa sul PC Windows (396 test, 0 file riscritti). Letti contratto di `/dispositivi` e `/registro` e Specifiche 5.7, 7.5, 7.7, 7.8; parere dell'Advisor. Confermate DFE-61 … DFE-68; P10 diviso in P10 (dispositivi) e P10-bis (registro); R-2 risolta nel backend; aggiunta R-3. Nessun codice | `docs(piani): conferma le decisioni di P10 su dispositivi e registro` |
| 27/12/2026 | P10 | Pagina Dispositivi (DFE-61 … DFE-63) e parti comuni di P9 in `lib/core/` (DFE-64). Rilettura con Opus: corretta la lettura dei `dettagli` di `LAVORO_IN_SOSPESO` (errore di P9) e aggiunte le prove mancanti. `scripts\verifica.ps1` passa (447 test). Manca la prova a mano | `feat(dispositivi): aggiunge la gestione dei PC e corregge i dettagli del lavoro in sospeso` |
| 27/12/2026 | P10-bis | Pagina Registro (DFE-65 … DFE-67): elenco a pagine, dettaglio, filtri, «Modifiche nel registro» da «PC» e «Utenza»; tolti i segnaposto. Rilettura dell'advisor. `scripts\verifica.ps1` passa (482 test). Manca la prova a mano | `feat(registro): aggiunge la consultazione del registro delle modifiche` |
| 28/12/2026 | P10-bis | R-3 risolta: filtro «Operazione» e nomi in italiano (DFE-67). DFE-69: difetto della «X» sotto la copertura riprodotto con due test e corretto. Trovato e non corretto DFE-70. Rilettura dell'advisor. `scripts\verifica.ps1` passa (488 test). Manca la prova a mano | `feat(registro): aggiunge il filtro per operazione e corregge la chiusura senza Server` |
| 28/12/2026 | P9, P10 | DFE-70 confermata e corretta: le finestre di salvataggio chiudono sé stesse anche con la domanda di chiusura sopra. Difetto riprodotto su tre finestre prima della correzione. Rilettura dell'advisor. `scripts\verifica.ps1` passa (493 test). Manca la prova a mano | `feat(registro): aggiunge il filtro per operazione e corregge la chiusura con salvataggi in corso` |
| 28/12/2026 | P9, P10 | DFE-71 confermata e scritta: la domanda di chiusura si chiude da sola a scritture finite, come «Resta». Prove aggiornate e nuove viste fallire prima della modifica. Rilettura dell'advisor. `scripts\verifica.ps1` passa (496 test). Manca la prova a mano | `feat(interfaccia): chiude la domanda di conferma quando il salvataggio finisce` |
| 28/12/2026 | P7-bis | `scripts\integrazione.ps1` e `test_integrazione/` (DFE-18): stato, accesso, scala del testo, utenze, dispositivi, lavoro in sospeso e registro contro l'API di prova. Nessuna modifica al client né al backend. Rilettura dell'advisor. `integrazione.ps1` passa due volte di seguito (24 prove); `scripts\verifica.ps1` passa (496 test) | `test(integrazione): aggiunge le prove di integrazione col backend` |
| 28/12/2026 | P6 … P10-bis | Prove a mano eseguite dall'utente: superate, tranne la nota sul silenzio (da rifare). Cinque punti: cursore al ritorno del collegamento (riprodotto con un test), campi rossi, codice in Win+V, testo dell'avviso dopo un accesso dell'interessato, grigio poco visibile: DFE-72 … DFE-76, proposte. Nessun codice | `docs(piani): registra gli esiti delle prove a mano di FE-1` |
| 28/12/2026 | P10, P10-ter | Confermate DFE-73 … DFE-76; DFE-72 scartata (vale DFE-43). Rifatta e superata la nota sul silenzio: P10 **Fatto**. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): registra le prove a mano e le correzioni confermate di FE-1` |
| 28/12/2026 | P10-ter | Scritte DFE-73 … DFE-76 con le prove; per DFE-74 nuovo codice C++ in `windows/runner`. `scripts\verifica.ps1` passa (502 test), `flutter build windows --debug` riesce. Manca la prova a mano | `fix: corregge errori dei campi, avvisi, righe spente e appunti del codice` |
| 28/12/2026 | P10-ter | Prove a mano superate. Su richiesta dell'utente il grigio delle righe spente è più chiaro (contrasto da 4,5:1 a 3:1, DFE-76), senza nuova prova a mano. `scripts\verifica.ps1` passa (502 test). P10-ter **Fatto** | `fix: corregge errori dei campi, avvisi, righe spente e appunti del codice` |
| 28/12/2026 | P11 | `README.md` del client con la prova a mano completa. `verifica.ps1` (502 test), `integrazione.ps1` (24 prove) e `flutter build windows --release` riescono. Aggiunta R-4. Manca la prova a mano: P11 resta «In corso» | `docs: aggiunge il README del client e la prova a mano di chiusura di FE-1` |
| 28/12/2026 | P11 | Giro breve di prove a mano superato; Specifiche controllate (scala non allineata a DFE-45, «mostra password» assente). P11 **Fatto**, fase FE-1 **conclusa**. Nessun codice | `docs(piani): chiude la fase FE-1` |
| 28/12/2026 | P11 | Aggiunti alle Specifiche i suggerimenti D-503 (scala del testo) e D-504 («Mostra password»), da accettare. Nessun codice | `docs(piani): registra i suggerimenti alle Specifiche` |
| 28/12/2026 | P11 | Suggerimenti D-503 e D-504 accettati dall'utente. R-4 ancora da portare nel backend. Nessun codice | `docs(piani): registra i suggerimenti accettati nelle Specifiche` |
| 28/12/2026 | P11 | R-4 risolta: README del backend allineato a D-503 in una sessione sul backend. Nessun codice | `docs(piani): segna risolta la richiesta R-4 al backend` |
