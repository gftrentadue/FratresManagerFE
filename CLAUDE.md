# FratresManagerFE – istruzioni di progetto

Client Flutter (Windows desktop) del gestionale dell'associazione Fratres. Il backend
(PostgreSQL + API FastAPI) è nel repository separato `..\FratresManagerBE`.

## Documenti di riferimento
- Requisiti funzionali (il cosa): https://claude.ai/artifact/2iVMeazrBuSSQfT815zWEJ
- Specifiche tecniche (il come): https://claude.ai/artifact/4dwERnRNHBTqdkq8gVDYwn
- Contratto dell'API: sezione «API» di `..\FratresManagerBE\README.md`. Il client usa solo ciò
  che è scritto lì. Da questo progetto non si modificano file del backend.

Il codice segue le Specifiche. Una scelta che non è nelle Specifiche o che le contraddice si
propone all'utente prima di scriverla; non si decide da soli.

## Prima di scrivere codice
- Il codice parte solo dopo una conferma esplicita dell'utente. L'accordo su una decisione, su
  una priorità o su un piano non vale da solo come via libera.
- Le proposte da confermare si presentano in chat una per una, con quattro voci: cosa tratta,
  impatto sul gestionale, da cosa nasce, cosa si propone con le alternative (dettaglio in
  `docs/piani/README.md`, «Durante il lavoro»).

## Piani di lavoro (leggere a inizio chat)
Ogni fase del client ha un piano in `docs/piani/`; il metodo e l'elenco delle fasi sono in
`docs/piani/README.md`.
- A inizio chat: aprire il piano della fase in corso, leggere «Stato attuale» e il passo
  corrente, e solo le sezioni delle Specifiche e del README del backend che il passo cita.
- Un passo per volta; le decisioni del client si chiamano DFE-nn.
- A fine passo, o prima di chiudere una chat lunga: verifica, aggiornamento del piano (stato,
  note per riprendere, diario) e messaggio di commit proposto.
- Una fase nuova parte scrivendo il suo piano dal modello e facendolo approvare prima del codice.

## Comandi
I comandi `flutter` e `dart` consentiti e vietati sono nel `CLAUDE.md` globale; chi esegue cosa in
questo repository è in `docs/piani/README.md`. I comandi `git` li esegue sempre l'utente.

Prima di dichiarare finito un lavoro, eseguire la verifica completa e riportare l'esito:

```powershell
.\scripts\verifica.ps1
```

Fa, in ordine, `flutter pub get`, `dart format .` (riscrive i file: quelli cambiati vanno nello
stesso commit), `flutter analyze` (fallisce anche sulle sole segnalazioni informative) e
`flutter test`.

- L'app la avvia l'utente con `flutter run -d windows`.
- Un pacchetto si aggiunge con `flutter pub add`, solo se previsto da una decisione confermata.

## Struttura del codice (DFE-9)
- `lib/core/`: parti comuni, in `configurazione/`, `api/`, `errori/`, `tema/`, `scala/`,
  `connessione/`, `interfaccia/` (widget comuni: riquadro dei messaggi, finestre di
  conferma, voci delle finestre, date, campo data, data di oggi, segni) e `navigazione/` (menu, guscio, pagina senza funzioni, conferma alla chiusura).
- `lib/features/<area>/` (`accesso`, `anagrafica`, `utenze`, `dispositivi`, `registro`): `dati/`
  (repository), `dominio/` (modelli), `interfaccia/` (schermate).
- `test/`: stessa struttura di `lib/`.

I file segnaposto con il solo commento e `library;` si cancellano quando nella cartella arriva il
primo file vero.

I widget Material si importano da `package:material_ui/material_ui.dart`, non da
`package:flutter/material.dart`.

## Dati
Nel repository, nei test e negli esempi solo dati sintetici. Il client non contiene mai dati di
donatori reali (dati sanitari, art. 9 GDPR); le prove a mano usano il backend locale con i dati
di sviluppo pseudonimizzati.

## Convenzioni
- Nomi del dominio in italiano, uguali alle Specifiche (`donatore`, `giornata_raccolta`,
  `prenotazione`); nomi tecnici secondo le convenzioni Dart.
- Date e ore sempre con fuso orario.

## Branch e commit (li esegue l'utente)
- `master`: solo versioni rilasciate, con tag `vX.Y.Z`.
- `develop`: integrazione.
- `feature/<descrizione>`, `fix/…`, `chore/…`, `docs/…` partono da `develop`.
- Messaggi in italiano, formato Conventional Commits.
