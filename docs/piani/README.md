# Piani di lavoro del client (FratresManagerFE)

Client Flutter del gestionale Fratres. Il backend (PostgreSQL + API FastAPI) è nel repository
separato `..\FratresManagerBE`. Ogni fase del client ha un piano in questa cartella: il piano è la
memoria del lavoro tra una chat e l'altra, come per il backend (`..\FratresManagerBE\docs\piani\`).

## Documenti di riferimento
- Requisiti funzionali (il cosa): https://claude.ai/artifact/2iVMeazrBuSSQfT815zWEJ
- Specifiche tecniche (il come): https://claude.ai/artifact/4dwERnRNHBTqdkq8gVDYwn
- **Contratto dell'API**: sezione «API» di `..\FratresManagerBE\README.md` (indirizzi, intestazioni,
  codici d'errore) e, a backend avviato, `http://127.0.0.1:8000/api/v1/docs`. Il client legge solo
  ciò che è scritto lì: un indirizzo o un campo che esiste nel codice del backend ma non nel
  README non si usa finché il backend non lo documenta.

## Fasi del client
Ogni fase del client parte quando il contratto che le serve è **documentato nel README del
backend**, non quando il codice del backend esiste.

| Fase | Contenuto | Si parte quando | Stato | Piano |
|---|---|---|---|---|
| FE-1 | Fondamenta, accesso, utenze, dispositivi, registro | Fase 2 del backend (conclusa) | Conclusa | [fase-1.md](fase-1.md) |
| FE-2 | Anagrafica: ricerca, scheda, inserimento, modifica, consensi, periodi, donazioni, unione, cancellazione, anonimizzazione | Fase 3 del backend (conclusa) | In corso | [fase-2.md](fase-2.md) |
| FE-3 | Calendario, prenotazioni, contatti, elenco da contattare, persone senza anagrafica, ospedale, avvisi, ricerca per le emergenze, regole, segno «premio da consegnare» tra i confermati | Passo P14 della fase 4 del backend (concluso: README con i codici d'errore) | Da iniziare | — |
| FE-4 | Giornata in tempo reale; premi delle benemerenze in coda e consegna dalla postazione | Fase 5 del backend (conclusa) | Da iniziare | — |
| FE-5 | Lavoro senza rete (Specifiche 7.5): copia locale, coda, sincronizzazione, calcolo di idoneità in Dart | Fase 6 del backend (conclusa) | Da iniziare | — |
| FE-6 | Report, esportazioni, messaggi; premi delle benemerenze: elenco per l'assemblea, consegne e loro annullamento, soglie | Fase 7 del backend conclusa (conclusa al 28/12/2026) | Da iniziare | — |

Fuori da tutte le fasi, in seguito (Requisiti e Specifiche): app Android (RNF-06), accesso da fuori
sede (RNF-14), avviso prima di sovrascrivere (RF-27), HTTPS con certificato interno (si prepara con
l'installazione sul Server).

Stati della fase: Da iniziare · In preparazione (piano scritto, decisioni aperte) · In corso ·
Conclusa.

## Da riprendere nei piani
Novità del backend da tenere presenti scrivendo il piano di una fase; il contratto sta nel suo
README.

- **FE-3, pannello «Avvisi»: copie di sicurezza** (27/12/2026). C'è un gruppo in più,
  `copie_di_sicurezza`, con voci che non si segnano come gestite e tipi che il client non conosce
  da ignorare: README del backend, sezione «Copie di sicurezza».
- **Ogni fase: riletture automatiche** (27/12/2026). La prima richiesta del giorno di una persona
  fa partire la copia di sicurezza; quelle che il client fa da solo sono escluse dal backend una
  per una (lettura della coda, battito, `/modifiche`, `/copia-locale`, flusso degli eventi). Se il
  client aggiunge un'altra rilettura automatica, per esempio del contatore degli avvisi, va
  segnalata al backend (BK-17, piano `..\FratresManagerBE\docs\piani\backup.md`).

- **FE-5: dimensione del testo senza rete** (28/12/2026). DFE-45 (il PC non conserva la scala) vale per la
  versione solo online: scrivendo il piano si decide che scala vede chi entra con la credenziale offline, che
  non la porta. Vedi R-4 in [fase-1.md](fase-1.md).
- **Installazione sul Server** (28/12/2026). Con l'associazione, tra le ultime cose: nomi dell'app (oggi quelli
  generati da `flutter create`), programma di installazione, cartella e aggiornamenti; serve anche HTTPS con il
  certificato interno.

## Come si lavora con un piano

### Chi esegue cosa: comandi consentiti e vietati
La fonte è il `CLAUDE.md` globale dell'utente (`%USERPROFILE%\.claude\CLAUDE.md`), applicato anche
da `settings.json` e da un hook; se cambia, vale quello e si allinea questa tabella. In questo
repository:

| Comandi | Chi li esegue |
|---|---|
| `flutter create`, `flutter pub get/add/remove/outdated`, `flutter analyze`, `flutter test`, `flutter build`, `flutter doctor`, `flutter --version` | Claude (strumenti Bash e PowerShell) |
| `dart format`, `dart analyze`, `dart fix` | Claude (strumenti Bash e PowerShell) |
| Ogni altro comando `flutter` o `dart`, compresi `flutter run` e `dart run` | L'utente |
| `git` (commit, branch, merge, push e ogni altro) | L'utente |
| Avvio del backend di prova e pulizia del suo database (`scripts\integrazione.ps1`, comando di R-2 del piano FE-1) | Claude |
| Creazione, una volta sola, del database `fratres_fe_test` (serve l'utente `postgres`) | L'utente |

Se un comando viene rifiutato, Claude non ritenta con varianti e non propone modi per aggirare il
blocco.

Ne seguono tre regole:
1. **Claude verifica da sé ciò che può**: lancia analisi, formattazione, test e compilazione e ne
   riporta l'esito. Quando serve un comando riservato all'utente, scrive il comando esatto e
   l'utente riporta l'esito (anche solo incollando l'errore).
2. **Ogni «Fatto quando» è un controllo ripetibile**: la verifica del client
   (`scripts\verifica.ps1`, che usa solo comandi consentiti) la esegue Claude; le prove a mano con
   `flutter run`, descritte passo per passo, le esegue l'utente. Un passo che richiede una prova a
   mano non è «Fatto» finché l'utente non ne ha riportato l'esito.
3. **Niente generazione di codice** (`build_runner`, `freezed`, `json_serializable`, generatori
   OpenAPI): richiede `dart run` o strumenti non consentiti, quindi i modelli si scrivono a mano.

### All'inizio di ogni chat
1. Aprire il piano della fase «In corso» o «In preparazione» (tabella sopra).
2. Leggere **Stato attuale**: passo corrente e prossima azione.
3. Leggere solo il passo corrente e le sezioni delle Specifiche e del README del backend che cita.
4. Se il passo è «In corso», ripartire dalle sue **Note per riprendere**.

### Durante il lavoro
- Un passo per volta; un passo finito corrisponde a un commit (lo fa l'utente).
- Una scelta che non è nelle Specifiche va nella tabella **Decisioni** come «Proposta» e si
  chiede all'utente; il codice che ne dipende aspetta la risposta. Le decisioni del client si
  chiamano DFE-nn.
- Quando si chiede di confermare una o più Proposte, in chat si spiega **ogni** decisione, anche
  quelle che sembrano ovvie, già nel primo messaggio che le presenta, con quattro voci:
  **cosa tratta**; **come impatta sul gestionale** (con esempi di cosa vede l'operatore);
  **da cosa nasce** (decisione, sezione delle Specifiche o problema); **cosa si propone**, con le
  alternative. Non bastano il rimando alla tabella, un riepilogo per titoli o la domanda «quali
  vuoi cambiare?».
- Una decisione confermata che cambia le Specifiche si riporta nel registro D-nn (appendice A),
  come suggerimento nel documento.
- Se il client scopre che il contratto dell'API è incompleto o scomodo, non lo aggira: lo annota
  in **Richieste al backend** nel piano della fase e lo propone all'utente, che decide se e dove
  portarlo nel piano del backend. Nessun file del backend si modifica da qui.
- Se emerge lavoro non previsto, si aggiunge un passo al piano invece di allargare quello corrente.

### Alla fine di un passo (o prima di chiudere una chat lunga)
1. Claude esegue il controllo del passo (di norma `.\scripts\verifica.ps1`) e ne riporta l'esito;
   se il passo prevede una prova a mano, la esegue l'utente e ne riporta l'esito.
2. Si aggiornano nel piano: stato del passo, **Note per riprendere** (se non è finito),
   **Stato attuale**, una riga nel **Diario**.
3. Claude propone il messaggio di commit (italiano, Conventional Commits, senza altro testo); il
   piano aggiornato fa parte dello stesso commit.

Quando la chat si allunga, conviene fermarsi a un passo concluso, aggiornare il piano e ripartire
in una chat nuova.

### Alla fine della fase
Tutti i passi «Fatto», verifica completa passata, prove di integrazione passate
(`scripts\integrazione.ps1`, DFE-18), prova a mano completa contro il backend locale,
fase «Conclusa» nella tabella sopra; si propone il merge in `develop`. La fase successiva parte
scrivendo il suo piano dal modello qui sotto e facendolo approvare prima del codice.

## Regole
- Nel repository, nei test e negli esempi **solo dati sintetici**. Il client non contiene mai
  dati di donatori reali (dati sanitari, art. 9 GDPR); le prove a mano usano il backend locale con
  i dati di sviluppo pseudonimizzati.
- Il piano non ripete le Specifiche né il README del backend: rimanda alle sezioni.
- Stati del passo: Da fare · In corso · Fatto · Bloccato (con il motivo).
- Branch come nel backend: `master` (solo versioni rilasciate, tag `vX.Y.Z`), `develop`,
  `feature/<descrizione>`, `fix/…`, `chore/…`, `docs/…` da `develop` (decisione DFE-13).

## Modello di piano

```markdown
# Fase FE-N – <titolo>

Branch: `feature/<nome>` · Specifiche: <sezioni> · Requisiti: <RF/RNF> · Backend: <fase e
sezioni del README>

## Stato attuale
- Passo corrente: PN – <titolo> (<stato>)
- Prossima azione: <una frase>
- In attesa dell'utente: <decisioni o conferme, oppure «niente»>

## Obiettivo e confini
<cosa c'è alla fine della fase; cosa resta fuori e in quale fase va>

## Decisioni
| # | Domanda | Proposta | Stato | Rif. |
|---|---|---|---|---|

## Passi
### P1 – <titolo>
- Stato: Da fare
- Specifiche: <sezioni>
- Cosa: <attività>
- File: <file o cartelle>
- Fatto quando: <verifica eseguita da Claude e, se serve, prova a mano dell'utente>
- Note per riprendere: —

## Richieste al backend
| # | Cosa manca o non va | Perché serve al client | Stato |
|---|---|---|---|

## Diario
| Data | Passo | Esito | Commit proposto |
|---|---|---|---|
```
