# Fase FE-2 – Anagrafica

Branch: `feature/fase_2` (da `develop`) · Specifiche: 5.2, 5.6, 5.7, 6.2 … 6.5, 6.15, 6.16, 7.3, 7.7,
7.8 · Requisiti: capitoli 4 e 10.2; RF-01, RF-02, RF-03, RF-23, RF-31, RF-33, RF-39, RF-43; RNF-07,
RNF-09, RNF-13 · Backend: fase 3 conclusa (README, «Anagrafica e ricerca», «Unione, cancellazione e
anonimizzazione delle schede», «Scritture», «Errori»; campi di richieste e risposte in `/api/v1/docs`)

## Stato attuale
- Passo corrente: P7 – Consensi e periodi (**Da fare**). P1, P2, P3, P4, P5, P6, P6-bis e P6-ter
  sono **Fatto**, con i commit di P6, P6-bis e P6-ter fatti.
- Prossima azione: P7, leggendo le sue note e, in P6 e P6-bis, quelle «Per P7 e P8».
- In attesa dell'utente: il via libera al codice di P7.

## Obiettivo e confini
Alla fine della fase LIVELLO_1, LIVELLO_2 e AMMINISTRATORE_SISTEMA cercano un donatore, aprono la
scheda, ne inseriscono di nuovi, modificano anagrafica, stato, consensi, periodi di non disponibilità
e storico delle donazioni, uniscono due schede doppie; LIVELLO_1 e AMMINISTRATORE_SISTEMA cancellano
e anonimizzano una scheda. LIVELLO_3 non vede nessuno di questi dati (7.7).

Fuori da questa fase:

| Cosa | Fase | Perché |
|---|---|---|
| Prenotazioni e contatti, anche nella scheda; idoneità a una data scelta | FE-3 | Stanno con calendario e telefonate |
| Gestione degli avvisi (la scheda li mostra soltanto) | FE-3 | È il pannello «Avvisi» |
| Persone senza anagrafica | FE-3 | Non compaiono nella ricerca e non hanno una scheda (6.14) |
| Premi delle benemerenze | FE-3, FE-4, FE-6 | RF-17: il segno tra i confermati (FE-3), la consegna in giornata (FE-4), elenco per l'assemblea e soglie (FE-6) |
| Lavoro senza rete, copia locale | FE-5 | 7.5 «in seguito» |

Conseguenza del confine con gli avvisi: l'elaborazione giornaliera (avvisi di età e passaggio a
NON_ATTIVO dopo i 70 anni) parte alla prima lettura del contatore «Avvisi» (6.3), che questo client
farà solo da FE-3. Fino ad allora una scheda oltre i 70 anni può risultare ancora attiva, senza
prima data utile.

## Punti del contratto da tenere presenti
Letti il 28/12/2026 nel README del backend (`develop`) e nelle rotte (`donatori.py`, `consensi.py`,
`periodi.py`, `donazioni.py`, `elenchi.py`, `unioni.py`, `cancella_scheda.py`,
`anonimizza_scheda.py`); se il backend cambia, il README vince.
- **Date senza orario.** Nascita, donazione, periodo, consenso: `AAAA-MM-GG`, senza fuso. Il
  formattatore di `data_api.dart` vale solo per gli istanti: ne serve uno a parte.
- **Modifica.** Solo i campi cambiati, con la `versione` letta; `null` svuota il campo, dove è
  ammesso. `eta_fertile` inviata, anche con lo stesso valore, registra la verifica di oggi.
- **Effetti del Server.** NON_ATTIVO annulla la prenotazione aperta (avviso
  `PRENOTAZIONE_ANNULLATA`) e toglie «benemerito»; un sesso diverso da F svuota l'età fertile;
  «telefono da verificare» e «da rivedere» si tolgono solo a mano.
- **Ricerca.** `GET /donatori?cerca=…`: 2 lettere o una cifra, al massimo 50 righe con `altri`;
  `matricola_unita` sulle schede unite. Il testo cercato è un dato personale.
- **Scheda.** Una sola lettura con periodi, donazioni, consensi e segnalazioni. 404 `SCHEDA_UNITA`
  con `id` e matricola della scheda che resta nei `dettagli`; una anonimizzata si legge ma non si
  scrive (409 `SCHEDA_ANONIMIZZATA`).
- **Versioni.** Consensi, periodi e donazioni hanno una versione propria. Cancellazione e
  anonimizzazione vogliono la versione della scheda **uguale** a quella salvata (409
  `SCHEDA_CAMBIATA`).
- **Unione.** L'anteprima dà tutti i gruppi di campi con `in_conflitto` (README, «Campi dell'unione»);
  `scelta_campi` vale `RESTA`, `ASSORBITA` o, solo per le note, `ENTRAMBE`. `luogo_nascita` porta il
  codice del comune, non il nome. La collisione di benemerenze ha `numero_donazioni`.
- **Dati di prova.** `prepara` crea i comuni `X001` … `X006` (due omonimi), «Ospedale di prova» e
  «Ospedale chiuso di prova», non attivo.
- **Elenchi.** `/comuni`, `/motivi-non-disponibilita`, `/tipi-donazione`, `/strutture`: tipi e
  strutture comprendono i non attivi (si mostrano, non si propongono).
- **Riletture.** Nessuna rilettura automatica nuova: andrebbe segnalata al backend (BK-17).
- **Dati.** Nomi, testo cercato e dati sanitari restano solo in memoria e spariscono con la sessione:
  mai in percorsi del router, log, messaggi d'errore o file. Test solo con dati sintetici.

## Decisioni
Scelte che le Specifiche non fissano; vanno confermate prima del codice che ne dipende. «Alt.» è
l'alternativa scartata. I dettagli di unione, cancellazione e anonimizzazione si decidono all'inizio
di P9 e P10.

| # | Domanda | Proposta | Stato | Rif. |
|---|---|---|---|---|
| DFE-77 | Che cosa c'è in FE-2 e che cosa no? | Come in «Obiettivo e confini». Gli avvisi della scheda si leggono senza «gestita»; prenotazioni e contatti non compaiono. Alt.: mostrarle in sola lettura nella scheda (`GET /donatori/{id}/prenotazioni` e `/contatti` esistono); gestire già gli avvisi | Confermata (28/12/2026) | 5.2, 6.19 |
| DFE-78 | Menu, pagine e guscio | Voce «Donatori» per L1, L2 e AMM, **prima** del menu: diventa la pagina dopo il login. L2 ha una sola voce: la colonna resta, senza `NavigationRail`, con la voce e sotto nome, ruolo ed «Esci» (oggi sotto le due voci la colonna sparisce, e con lei «Esci»). Percorsi `/donatori`, `/donatori/nuovo` e `/donatori/<id>` (solo l'identificativo); il controllo dei permessi accetta le pagine sotto una voce e il menu evidenzia la voce madre. Cartella `lib/features/anagrafica/`. Aggiorna DFE-9, DFE-50 e DFE-51. Alt.: «Donatori» dopo le altre voci; per L2 una barra in alto con «Esci»; cartella `donatori/` | Confermata (28/12/2026) | 7.7, DFE-50, DFE-51 |
| DFE-79 | Come si cerca | Un campo solo, col cursore già dentro; si cerca dopo una pausa di circa 0,3 s, da 2 lettere o 1 cifra; vale solo la risposta all'ultimo testo. Colonne Matricola, Cognome e nome, Nato il, Telefono, Stato, con i segni «65 anni», «data di nascita mancante», «matricola N unita nella M»; con `altri`, «Ci sono altri risultati: precisare la ricerca». `RICERCA_TROPPO_CORTA` è un suggerimento, non un errore. Riga o Invio aprono la scheda; tornando indietro testo e risultati ci sono ancora (riletti), fino all'uscita. «Nuovo donatore» sta qui. Alt.: cercare con Invio (meno richieste, ma i Requisiti vogliono i risultati mentre si scrive); ricerca vuota a ogni ritorno | Confermata (28/12/2026) | RF-01, RNF-09, 5.2 |
| DFE-80 | Com'è fatta la scheda | Pagina intera che scorre, con «Indietro»: intestazione (nome, matricola, stato mostrato, segni, «prima data utile» con «può essere già passata», «idoneo oggi» con i motivi in italiano), poi Anagrafica, Recapiti, Dati sanitari e preferenze, Consensi, Periodi, Donazioni, Avvisi. «Sospeso fino al…» e, per un periodo personale in corso, «non disponibile fino al…». I dati sanitari si vedono subito. Con la scheda cambiata altrove: «Aggiorna», e rilettura dopo ogni scrittura. «Modifiche nel registro» per L1 e AMM (solo la riga del donatore). Alt.: schede a linguette (meno scorrimento, ma nascondono); finestra sopra la ricerca (stretta a 150 %); dati sanitari nascosti finché non si chiedono | Confermata (28/12/2026) | 5.2, 6.4, 6.5, 7.7 |
| DFE-81 | Come si inserisce e si modifica | Scheda in lettura; ogni sezione ha «Modifica», che apre una finestra con i soli suoi campi e invia solo quelli cambiati. «Nuovo donatore»: una pagina con gli stessi gruppi, obbligatori solo cognome, nome e codice fiscale; dopo «Crea» si apre la scheda con «Matricola assegnata: N». Lasciando la pagina (menu, «Indietro», «Esci», la «X») con dati scritti o una creazione dall'esito incerto si chiede conferma. Errori dei campi come DFE-73. Alt.: un modulo unico per tutta la scheda con «Salva» (più rapido per correggere molte cose, ma si modifica per sbaglio); inserimento con soli tre campi e il resto dopo; «Nuovo donatore» in una finestra, come in FE-1 (non si può uscire per sbaglio, ma a 150 % è stretta) | Confermata (28/12/2026) | RF-02, RF-39, 7.3 |
| DFE-82 | Stato, età fertile e segni di controllo | Azioni a parte, mai effetto di un'altra modifica: **«Cambia stato»** (NON_ATTIVO chiede il motivo e conferma, avvisando che una prenotazione aperta si annulla); **«Verifica età fertile»** Sì/No, solo per le donne, con la data dell'ultima verifica; **«Togli il segno»** su «telefono da verificare» e «da rivedere», con conferma. Alt.: campi del modulo di modifica (una conferma dell'età fertile potrebbe partire senza che l'operatore l'abbia chiesta) | Confermata (28/12/2026) | RF-03, 6.2, 5.2 |
| DFE-83 | Codice fiscale e doppioni | Il client toglie gli spazi, mette le maiuscole e controlla 16 lettere o cifre; il carattere di controllo lo verifica il Server, di cui si mostra il messaggio. `CODICE_FISCALE_GIA_PRESENTE` e `SCHEDA_UNITA` offrono «Apri la scheda». Nessun avviso su nomi uguali. Alt.: verificare il carattere di controllo anche nel client (la regola esisterebbe due volte) | Confermata (28/12/2026) | RF-02, 6.15 |
| DFE-84 | Date, comuni e giorni preferiti | Date scritte a tastiera `gg/mm/aaaa` (giorno e mese anche di una cifra, `5/2/1980`; anno sempre di quattro), con un pulsante calendario. Comune di nascita scelto da elenco scrivendo 2 lettere (si salva il codice); se c'è solo il testo di Access si mostra e resta finché non si sceglie. Comune di residenza: testo libero con gli stessi suggerimenti. Giorni preferiti: 7 caselle e «Solo weekend», «Venerdì–domenica», «Tutti». Alt.: date solo dal calendario (lento per una nascita); residenza solo da elenco (rifiuterebbe frazioni e testi già presenti) | Confermata (28/12/2026) | 5.2, 6.5 |
| DFE-85 | Consensi | Griglia fissa: WhatsApp ed email per Prenotazioni, Generali, Donazioni, Assemblea; una riga assente è «Non raccolto». Si tocca una casella: stato (Sì o No; «Non raccolto» solo se il consenso esiste già), data vuota con pulsante «Oggi», modo (accettazione, telefonata, modulo; «migrazione» si vede e non si sceglie). Alt.: data di oggi già scritta (registrerebbe una data mai controllata); elenco dei soli consensi registrati. La «data del consenso privacy» si mostra con i recapiti finché C.7 non è decisa | Confermata (28/12/2026) | 5.7, C.7 |
| DFE-86 | Periodi e donazioni | Due elenchi nella scheda con «Aggiungi»; riga → finestra per correggere o cancellare (conferma). Periodi: motivo senza quelli automatici (uno già presente resta), con accanto la durata proposta; la fine si può lasciare vuota e la calcola il Server, ed è obbligatoria se il motivo non ha durata; in modifica «Calcola la fine dalla durata del motivo» è una scelta esplicita. Donazioni: nota obbligatoria (500 caratteri), si propongono solo tipi e strutture attivi, i vecchi restano leggibili; le non conteggiate sono segnate. Alt.: modifica in riga | Confermata (28/12/2026) | RF-23, RF-31, 6.4, 6.16 |
| DFE-87 | Unione, cancellazione e anonimizzazione: da dove partono e chi le vede | Dalla scheda. «Unisci con un'altra scheda» cerca la seconda e apre il confronto. «Cancella» e «Anonimizza» per L1 e AMM; L2 li vede spenti con la ragione (DFE-55). Una scheda anonimizzata è tutta in sola lettura. Con una prenotazione aperta si mostra il messaggio del Server: se è da contattare o confermata si può prima passare la scheda a NON_ATTIVO, che la annulla (DFE-82); una di chi è già presente si chiude in giornata. Alt.: voce di menu «Schede doppie»; nascondere le azioni a L2 | Confermata (28/12/2026) | RF-33, RF-43, 7.7 |
| DFE-88 | Prove e ordine del lavoro | Come FE-1: prove automatiche per passo (modelli, repository sul Server finto, azioni per ruolo, 150 % in 1280×720), casi di integrazione nel passo che li rende possibili, rilettura con un modello più potente a fine passo, passi P2 … P11 con un commit ciascuno. Prova a mano **alla fine di ogni passo che ha schermate**; se non è possibile vale DFE-44. Alt.: prove a mano tutte insieme prima della chiusura | Confermata (28/12/2026) | DFE-11, DFE-18, DFE-44 |
| DFE-89 | «Idoneo oggi» e «prima data utile» di un donatore non attivo | Si corregge il backend (R-9): per un non attivo la scheda non presenta né l'una né l'altra, restano stato e motivo. Il Server li calcola senza guardare lo stato, mentre tra le giornate utili un non attivo non ne ha nessuna (D-301, D-302). Alt.: nasconderli solo nel client; lasciarli come li dà il Server | Confermata (29/12/2026) | 5.2, 6.5, DFE-80 |
| DFE-90 | Quale data utile mostra la scheda, e dove sta l'indisponibilità personale (dalla prova a mano di P4) | La prima data utile **da oggi in poi**, calcolata dal Server solo per la scheda, senza «può essere già passata»; «non disponibile fino al» dentro «Stato», senza la riga «Disponibilità». Oggi la data è quella della regola, anche passata e anche prima di un periodo in corso. La data richiede il backend (R-10) e rivede D-293; l'elenco da contattare continua a usare quella di oggi. Alt.: lasciare tutto, con un'etichetta più chiara; non mostrare le date passate. La data di oggi (del PC) sta nella barra in fondo, su tutte le schermate (chiesto dall'utente) | Confermata (29/12/2026) | 6.5, D-293, DFE-35, DFE-80 |
| DFE-91 | Che cosa mostra «Età fertile» in «Nuovo donatore», perché sia allineata a ciò che salva il Server (il backend non cambia) | Il campo c'è solo con sesso F, con un messaggio sempre visibile sotto. **Meno di 48 anni:** mostra «Sì», senza voce vuota, con «Consigliato: SÌ (meno di 48 anni).»; il «Sì» non si invia (il Server lo mette senza data di verifica), si invia solo il «No». **48 anni compiuti o più:** vuoto, con «Da verificare alla prima occasione.». **Senza data di nascita:** vuoto, con «Manca la data di nascita: da verificare alla prima occasione.». Dopo una scelta che si invia il messaggio è «Risulterà verificata oggi». Gli anni si contano come nel Server (29 febbraio → 1° marzo). Alt.: info-button con tooltip; inviare anche il «Sì» scelto di nuovo (registra una verifica); «Sì (automatico)» come voce vuota | Confermata (29/12/2026) | 6.2, Requisiti 4.3, D-209, D-236 |
| DFE-92 | La «X» senza collegamento con dati scritti in un modulo | Come DFE-69, che però è stata decisa per una scrittura in corso: la «X» e Alt+F4 chiudono subito e i dati scritti si perdono. Alt.: la domanda sopra la copertura «Non collegato» (tocca la struttura del guscio) | Confermata (29/12/2026) | DFE-69, DFE-81 |
| DFE-93 | Da quali uscite, e con che messaggio quando non c'è niente in sospeso? (richiesta dell'utente dalla prova di P6: la conferma c'è sempre) | «X» e Alt+F4: «Chiudere Fratres Manager?», «Resta» / «Chiudi»; «Esci»: «Uscire dal gestionale?», «Resta» / «Esci»; anche alla schermata di accesso. Dove oggi c'è un messaggio che dice che cosa si perde, resta quello, senza seconda domanda. Non chiedono le uscite che non decide l'operatore (sessione terminata dal Server) e il cambio di pagina. Alt.: solo la «X»; nessuna domanda al login | Confermata (30/12/2026) | DFE-42, DFE-81 |
| DFE-94 | I moduli che oggi perdono dati senza dirlo | Messaggio che dice che cosa si perde anche per «Nuova utenza» e «Modifica utenza», nome del PC e codice di primo accesso a schermo (non si può rileggere). Alt.: lì solo il messaggio generico | Confermata (30/12/2026) | DFE-59, DFE-81 |
| DFE-95 | La «X» senza collegamento | La «X» e Alt+F4 continuano a chiudere subito, anche con dati scritti: DFE-69 e DFE-92 restano, ed è l'unica eccezione a DFE-93. Alt.: la domanda sopra la copertura «Non collegato» (tocca la struttura del guscio) | Confermata (30/12/2026) | DFE-69, DFE-92 |
| DFE-96 | Il codice di primo accesso copiato resta negli appunti se si chiude l'app con la sua finestra aperta, ed **è ancora valido**: il Server non sa della chiusura (lo annullano solo l'uso, un codice nuovo, la reimpostazione o la riattivazione; la disattivazione ne impedisce l'uso) | La domanda di chiusura resta con le sue due frasi, senza avviso sugli appunti (scelto dall'utente il 30/12/2026). Prima di chiudere, anche senza collegamento, l'app aspetta che gli appunti si svuotino, se contengono ancora il codice. Alt.: lasciare com'è; annullare il codice generandone uno nuovo (annullerebbe anche uno già consegnato, e non funziona senza collegamento) | Confermata (30/12/2026) | DFE-59, DFE-74, DFE-95, D-156 |

## Passi

### P1 – Decisioni di avvio
- Stato: Fatto (28/12/2026)
- Specifiche: 5.2, 6.15, 6.16, 7.7, 7.8
- Cosa: l'utente conferma o corregge DFE-77 … DFE-88 e decide le richieste al backend.
- File: questo piano, `docs/piani/README.md`.
- Fatto quando: nessuna riga «Proposta» tra quelle che il passo successivo richiede (DFE-77,
  DFE-78, DFE-84, DFE-88).
- Note per riprendere: —

### P2 – Basi: menu, pagine, date ed elenchi di valori
- Stato: Fatto (28/12/2026)
- Specifiche: 5.7, 7.7
- Cosa: voce «Donatori», guscio con una sola voce, percorsi (DFE-78) con pagine segnaposto
  provvisorie, che P3, P4 e P5 sostituiscono; formattatore e campo delle date senza orario (DFE-84);
  modelli e repository dei quattro elenchi; cartella `anagrafica/` e `CLAUDE.md`.
- File: `lib/core/navigazione/`, `lib/core/api/data_api.dart`, `lib/core/interfaccia/`,
  `lib/features/anagrafica/`, `lib/app.dart`, `CLAUDE.md`, `test/`.
- Fatto quando: test su voci per i 4 ruoli, L2 con «Esci», `/donatori/<id>` permesso a L1, L2 e AMM
  e non a L3, date senza spostamenti di giorno, elenchi; `.\scripts\verifica.ps1` passa; rilettura;
  prova a mano (ingresso come L1 e L2).
- Note per riprendere: prova a mano superata (ingresso come L1 e L2, 150 %). Il campo data e gli
  elenchi non hanno ancora una schermata: li coprono le prove automatiche e di integrazione. Il campo
  data è `CampoData`, e il valore si legge con
  `leggiGiornoScritto` dopo aver convalidato il `Form` (un testo sbagliato solleva `FormatException`,
  non vale «vuoto»). Giorno e mese di una cifra (`5/2/1980`) sono ammessi: confermato il
  29/12/2026 e scritto in DFE-84.

### P3 – Ricerca
- Stato: Fatto (29/12/2026)
- Specifiche: 5.2
- Cosa: pagina Donatori (DFE-79), al posto del segnaposto.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su pausa prima della ricerca, risposta vecchia scartata, `altri`, matricola
  unita, ricerca troppo corta, errore di rete senza svuotare i risultati, testo tenuto al ritorno e
  dimenticato all'uscita, L3 senza pagina, 150 %; `verifica` e `integrazione` passano; rilettura;
  prova a mano.
- Note per riprendere: prova a mano superata. La ricerca vive finché c'è il guscio
  (`ConservaRicerca` in `app.dart`) e si rilegge quando la sua rotta torna in primo piano: «Indietro»
  dalla scheda (P4) non richiede altro. Il suggerimento «Scrivi almeno 2 lettere o una matricola»
  compare con un carattere solo e non a campo vuoto (chiesto dall'utente il 29/12/2026). Invio apre
  la scheda dalla riga che ha il cursore; nel campo cerca subito e non apre niente, perché il primo
  risultato può essere del testo precedente (lettura di DFE-79 segnalata all'utente, che non ha
  chiesto di cambiarla).

### P4 – Scheda in lettura
- Stato: Fatto (29/12/2026)
- Specifiche: 5.2, 6.3 … 6.5, 7.7
- Cosa: `GET /donatori/{id}` e la pagina di DFE-80 al posto del segnaposto, con tutte le sezioni in
  sola lettura, scheda unita, scheda anonimizzata e «Modifiche nel registro».
- File: `lib/features/anagrafica/`, `lib/app.dart`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su ogni stato mostrato e motivo di «non idoneo», campi vuoti, valori
  sconosciuti mostrati come arrivano, `SCHEDA_UNITA` con «Apri la scheda», 150 %; `verifica` e
  `integrazione` passano; rilettura; prova a mano.
- Note per riprendere: prova a mano superata (riferita dall'utente il 29/12/2026), dopo
  l'adeguamento a R-9 (DFE-89) e a R-10 (DFE-90). La scheda è `PaginaScheda` con `LetturaScheda`; si legge all'apertura e con «Aggiorna» o
  «Riprova».
  - Scelte di dettaglio che DFE-80 non fissa, segnalate all'utente: fattore RH «Positivo» o
    «Negativo»; testi italiani di motivi, origine e avvisi; colonna «Origine» nelle donazioni; di
    una scheda anonimizzata solo l'anno di nascita; da «Modifiche nel registro» si torna con il
    menu.
  - «Fino al»: i periodi sovrapposti o contigui si concatenano (Specifiche 6.5 e 6.18, D-357) sul
    giorno `oggi` della scheda; se non ne copre nessuno, «Sospeso» resta senza data.
  - `da_rivedere`: le Specifiche 8.4 non ne elencano i valori, si mostra il testo com'è.
  - Di DFE-90 sono fatti «non disponibile fino al» dentro «Stato» e la data di oggi nella barra
    (`DataDiOggi`), e la data utile da oggi (R-10).
  - La prova di integrazione sul non attivo segue R-9: idoneità e date vuote, motivo
    `NON_ATTIVO`.
  - Prova a mano: `.\scripts\donatori_prova.ps1` ora aggiunge anche periodi, donazioni, consensi,
    avvisi e il comune `X001`, già caricati in `fratres_dev`. Le date dei periodi partono dal giorno
    del primo lancio e non si rinnovano: «Di Collaudo Nicolò» è non disponibile fino al 18/01/2027,
    «D'Àlbero Giulia» è sospesa fino al 12/02/2027. Scheda anonimizzata e scheda unita si provano
    solo con i test.

### P5 – Inserimento
- Stato: Fatto (29/12/2026)
- Specifiche: 5.2, 6.15, 7.3
- Cosa: «Nuovo donatore» (DFE-81, DFE-83, DFE-84, DFE-91, DFE-92).
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su obbligatori, corpo senza i campi vuoti, matricola letta dalla risposta,
  codice fiscale già presente con «Apri la scheda», «Riprova» con la stessa operazione, 150 %;
  `verifica` e `integrazione` passano; rilettura; prova a mano.
- Note per riprendere: la pagina è `PaginaNuovoDonatore`, il corpo si compone in
  `corpoNuovoDonatore` (senza i campi vuoti), la matricola sta in `RispostaScrittura.dati`.
  `eta_fertile` non si invia se l'operatore non l'ha scelta; sotto i 48 anni il «Sì» non si invia
  mai (lo mette il Server, senza data), il «No» sì (DFE-91, `etaFertileDaInviare`). La soglia è
  scritta anche nel client (`etaLimiteFertile`): se cambia nel backend va cambiata qui.
  - La conferma all'uscita è in `core/navigazione`: chi ha un modulo si registra in `ModuloAperto`
    e menu e «Indietro» (`onExit` della rotta), «Esci» e «X» passano da `confermaAbbandono`.
  - `CampoComune` (nascita: scelta obbligatoria dall'elenco; residenza: testo libero) e
    `CampoGiorniPreferiti` servono anche alle finestre di P6.
  - Scelte di dettaglio che DFE-81, DFE-83 e DFE-84 non fissano, segnalate all'utente: nell'email
    il client controlla solo la chiocciola, come il Server; sotto il comune scelto c'è il codice
    catastale; giorni preferiti tutti o nessuno non si inviano; «Età fertile» c'è solo con sesso F
    (che cosa mostra: DFE-91); durante l'invio menu e «Indietro» non fanno niente; anche
    «Apri la scheda» chiede conferma; cognome e nome usano il controllo dei nomi delle utenze
    (stessa regola del Server per i donatori).
  - Limite di DFE-81: senza collegamento la «X» chiude subito anche con dati scritti (DFE-92).
  - Prova a mano, con dati inventati: «Crea» a modulo vuoto (tre errori); con qualcosa scritto,
    menu, «Indietro», «Esci» e «X» chiedono, e «Resta» tiene i dati; inserimento con tutti i campi
    (codice `ZZZAAA80A01Z901I`), comune di nascita scritto e scelto anche da tastiera, data dal
    calendario; scheda con «Matricola assegnata: N»; stesso codice di nuovo: messaggio e «Apri la
    scheda»; secondo inserimento (`ZZZAAA80A01Z902N`) con i soli obbligatori, a 150 %.
    Per DFE-91: scegliendo «Femmina» e cambiando la data di nascita (nessuna, sotto i 48 anni, 48 o
    più) cambiano il campo e il messaggio; con «Maschio» il campo non c'è. Il codice `…901I` si
    inserisce con una donna sotto i 48 anni (scheda: «Sì», senza data di verifica); una di 48 o più
    con `ZZZAAA80A01Z903P` e una senza data con `ZZZAAA80A01Z904R` (scheda: promemoria «età fertile
    da verificare»).
  - Prova a mano superata (riferita dall'utente il 29/12/2026).
  - In `fratres_dev` non ci sono i comuni veri (arrivano con la migrazione): lo script dei donatori
    ora vi mette quelli inventati `X001` … `X006` («Borgo di Prova», «Borgo Sintetico», «Città
    Esempio», «Sant'Esempio di Prova» e due «Castro di Prova»). Corretto l'errore del campo quando
    nessun comune si trova o l'elenco non risponde: dice di correggere o lasciare vuoto.

### P6 – Modifica, stato e segni
- Stato: Fatto (30/12/2026)
- Specifiche: 5.2, 6.2, 6.6, 7.3
- Cosa: finestre di modifica per sezione e azioni di DFE-81 e DFE-82.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su soli campi cambiati, `null` per svuotare, `eta_fertile` mai inviata da una
  modifica, motivo obbligatorio, avviso di prenotazione annullata, conflitto di versione, scheda
  anonimizzata o unita nel frattempo, 150 %; `verifica` e `integrazione` passano; rilettura; prova a
  mano.
- Note per riprendere: codice, prove e rilettura fatti. Il corpo si compone in
  `dominio/modifica_donatore.dart` (`soloCambiati`); le finestre per sezione sono in
  `finestre_modifica.dart`, le azioni in `finestre_azioni.dart`, l'esito che la pagina mostra in
  `esito_scheda.dart`.
  - Per P7 e P8: `FinestraScheda` scrive solo con `PATCH /donatori/{id}`; per consensi, periodi e
    donazioni l'invio va passato come parametro. `codiciSchedaCambiata` ha i tre codici della scheda:
    vanno aggiunti `PERIODO_NON_TROVATO`, `DONAZIONE_NON_TROVATA` e `CONSENSO_NON_TROVATO`.
  - «La scheda era cambiata» si dice solo se la versione sale di più di 1 e non si sta tornando
    ATTIVO (lì il ricalcolo delle benemerenze la può far salire da sé).
  - `CampoComune` non suggerisce finché il testo è quello con cui si è aperto: prima, con un clic e
    Invio, un comune omonimo salvato passava al primo dell'elenco.
  - Scelte di dettaglio che DFE-81 e DFE-82 non fissano, segnalate all'utente: «Salva» è spento
    finché non cambia niente e si controllano i soli campi cambiati; «Cambia stato» è una finestra
    sola con «Conferma», e corregge anche il motivo di chi è già non attivo; «Verifica età fertile»
    non ha una risposta già scelta; «Annulla», Esc e il clic fuori scartano i dati senza chiedere,
    come in FE-1, mentre la «X» chiede; «Apri la scheda» dalla finestra chiede conferma; i pulsanti
    si spengono su una scheda anonimizzata o se la rilettura fallisce; dopo una scrittura la pagina
    dice «Scheda modificata.», «Stato cambiato.», «Verifica registrata.» o «Segno tolto.».
  - Limite delle prove: l'integrazione dimostra che il Server accetta i due corpi che tolgono i
    segni, non che tolga un segno presente (l'API non li crea): lo copre la prova a mano. L'avviso di
    prenotazione annullata è invece provato sul Server vero.
  - Prova a mano superata (riferita dall'utente il 30/12/2026). Al punto 5 l'avviso c'era ma
    passava inosservato (testo grigio sotto «Sesso»): ora è in un riquadro. Rimettendo «Femmina»
    l'età fertile resta vuota, come vogliono le Specifiche 6.2.
  - «Da rivedere» (Requisiti 4.1 e 12.1, Specifiche 5.2): la migrazione del backend non lo scrive
    ancora (R-11).
  - Prova a mano, con dati inventati (`.\scripts\donatori_prova.ps1` mette i due segni su
    «Senzadata Piero»):
    1. «D'Àlbero Giulia», «Modifica» in Anagrafica: «Salva» è spento; si cambia il nome e si salva
       («Scheda modificata.»). Si riapre e «Annulla»: il messaggio sparisce.
    2. Recapiti: si svuota il telefono e si scrive un CAP; nella scheda il telefono è «—».
    3. Anagrafica: nel comune di nascita già scritto, un clic e Invio non cambiano niente; poi si
       scrive «Castro», si sceglie uno dei due e si salva.
    4. Dati sanitari: gruppo, «Solo weekend», note. «Verifica età fertile»: «Sì» o «No», e la data
       della verifica è quella di oggi.
    5. «Verifica età fertile» (se il dato è vuoto non c'è niente da avvisare), poi Anagrafica,
       sesso «Maschio»: compare il riquadro, e salvando il dato si svuota. Rimettendo «Femmina»
       resta «—», con il segno «età fertile da verificare».
    6. «Cambia stato», «Non attivo»: senza motivo non passa; con il motivo, avviso, «Conferma»,
       «Stato cambiato.». Poi di nuovo «Attivo».
    7. «Senzadata Piero»: si tolgono i due segni, con conferma; i due pulsanti spariscono.
    8. Con una finestra aperta e dati scritti, la «X»: chiede, e «Resta» li tiene.
    9. A 150 %, le finestre si scorrono e i pulsanti si raggiungono.

### P6-bis – Conferma all'uscita
- Stato: Fatto (30/12/2026)
- Specifiche: —
- Cosa: DFE-93, DFE-94, DFE-95 (richiesta dell'utente del 30/12/2026).
- File: `lib/app.dart`, `lib/core/navigazione/`, `lib/features/utenze/`, `lib/features/dispositivi/`,
  `test/`.
- Fatto quando: test su «X» ed «Esci» con e senza dati scritti, con una scrittura in corso, al
  login e con i moduli di DFE-94; senza collegamento si chiude ancora subito; una domanda sola anche
  premendo due volte; `verifica` e `integrazione` passano; rilettura; prova a mano.
- Note per riprendere: codice, prove e rilettura fatti; prova a mano superata (riferita dall'utente
  il 30/12/2026). Dal punto 4: chiudendo con il codice a schermo dopo «Copia», il codice si incolla
  ancora (difetto precedente a questo passo, va in P6-ter).
  - Le domande stanno in `conferma_chiusura.dart`: `confermaAbbandono` (quella semplice con
    `ModuloPulito`, mai per menu e «Indietro») e `confermaSeScritturaInCorso`; tutte e due usano
    `ModuloAperto.domandaAperta`, così ce n'è una sola. Dopo il «Chiudi» `app.dart` non chiede più
    (`_chiusuraConfermata`), anche con l'uscita ancora in corso.
  - Senza sessione (accesso, primo accesso) la domanda non usa `FinestraProtetta`, che si
    toglierebbe da sola: la «X» non chiuderebbe mai.
  - **Per P7 e P8:** ogni nuova finestra con dati si registra in `ModuloAperto`, altrimenti riceve
    solo la domanda semplice. I testi comuni sono `abbandonoModifiche` e `abbandonoModificaIncerta`
    (`modulo_aperto.dart`).
  - Nelle prove «Esci» e la «X» si confermano con `esciConfermando` e `confermaDomanda`
    (`prova_app.dart`), che fanno passare solo 200 ms.
  - Scelte di dettaglio che DFE-94 non fissa, segnalate all'utente: «Abbandonare la nuova utenza?»,
    «Abbandonare le modifiche?», «Non so se l'utenza è stata creata», «Non so se la modifica è stata
    registrata», «Chiudere senza aver consegnato il codice?». Le finestre di sola conferma
    (disattiva, reimposta, revoca…) dall'esito incerto danno la domanda semplice: DFE-94 non le
    comprende.
  - Prova a mano, con dati inventati:
    1. Alla pagina di accesso: «X», «Resta»; Alt+F4, «Chiudi».
    2. Dentro, senza finestre aperte: «Esci» e «X» chiedono; Alt+F4 due volte dà una domanda sola;
       menu e «Indietro» non chiedono.
    3. «Nuova utenza» vuota, «X»: domanda semplice; con un nome scritto: dice che cosa si perde, e
       «Resta» lo tiene. Lo stesso con «Modifica» di un'utenza e, da amministratore, «Rinomina».
    4. Codice di primo accesso a schermo, di un'utenza inventata: la «X» avvisa anche dopo «Copia».
       Poi «Chiudi comunque» e Ctrl+V nel Blocco note: annotare se il codice si incolla ancora.
    5. «Nuovo donatore» con dati scritti: «Esci» e «X» fanno una domanda sola, sui dati.
    6. Backend spento e «Nuova utenza» compilata: comparsa la copertura, la «X» chiude subito.
    7. A 150 %: la domanda e i pulsanti si vedono interi.

### P6-ter – Appunti alla chiusura
- Stato: Fatto (30/12/2026)
- Specifiche: 7.8
- Cosa: DFE-96.
- File: `lib/app.dart`, `lib/core/navigazione/`, `lib/features/utenze/`, `test/`.
- Fatto quando: test su «X» con e senza collegamento, seconda «X» durante lo svuotamento, altro
  testo negli appunti, «Resta», canale degli appunti che non risponde (si chiude lo stesso);
  `verifica` passa; rilettura; prova a mano con Ctrl+V nel Blocco note, con il backend acceso e
  spento.
- Note per riprendere: codice, prove e rilettura fatti; prova a mano superata in tutti i punti
  (riferita dall'utente il 30/12/2026).
  - Un modulo dice che cosa fare prima della chiusura in `ModuloAperto.registra`
    (`primaDiChiudere`); `app.dart` lo avvia prima dell'uscita e lo aspetta al massimo 1 s
    (`limitePrimaDiChiudere`), anche senza collegamento. Il codice resta nella finestra.
  - Resta fuori l'arresto forzato dell'app (e di Windows).
  - Prova a mano, con un'utenza inventata:
    1. Codice a schermo, «Copia», «X», «Resta»: Ctrl+V nel Blocco note incolla ancora.
    2. «X», «Chiudi comunque», Ctrl+V: non incolla il codice.
    3. Di nuovo codice e «Copia», poi backend spento: comparsa la copertura, «X»; Ctrl+V non
       incolla il codice.
    4. Codice, «Copia», poi si copia una parola nel Blocco note, «X», «Chiudi comunque»: Ctrl+V
       incolla ancora la parola.

### P7 – Consensi e periodi
- Stato: Da fare
- Specifiche: 5.7, 6.4
- Cosa: DFE-85 e la parte periodi di DFE-86.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su `POST` se il consenso manca e `PATCH` se c'è, `CONSENSO_GIA_PRESENTE`,
  motivi automatici, fine inviata come `null` solo su richiesta, `DATA_FINE_OBBLIGATORIA`,
  cancellazione, 150 %; `verifica` e `integrazione` passano; rilettura; prova a mano.
- Note per riprendere: dopo ogni scrittura si rilegge la scheda (cambia lo stato mostrato e l'idoneità).

### P8 – Storico delle donazioni
- Stato: Da fare
- Specifiche: 6.16
- Cosa: la parte donazioni di DFE-86.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su nota obbligatoria, centro svuotato con `null`, data futura e data già usata,
  tipo o struttura non attivi già presenti, cancellazione, 150 %; `verifica` e `integrazione`
  passano; rilettura; prova a mano.
- Note per riprendere: una donazione può cambiare anche la riga del donatore (benemerito): si rilegge
  la scheda, perché P10 vuole la versione esatta.

### P9 – Unione delle schede doppie
- Stato: Da fare
- Specifiche: 6.15
- Cosa: decisioni di dettaglio (confronto campo per campo e collisioni), poi anteprima ed esecuzione.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: le prove delle decisioni di dettaglio; `verifica` e `integrazione` passano;
  rilettura; prova a mano.
- Note per riprendere: nel client le scelte si tengono per scheda (A o B) e diventano
  `resta`/`assorbita` solo all'invio, altrimenti cambiando la scheda che resta si invertono. Da
  trattare: `forzata`, `risolvibile: false`, `CONSEGNA_DIVERSA`, `UNIONE_DA_RIFARE` (si rifà
  l'anteprima), `UNIONE_NON_POSSIBILE`; due versioni, quindi niente controllo «più uno» sulla
  risposta. R-5 e R-6 risolte: i nomi dei comuni di nascita da confrontare si leggono con
  `GET /donatori/{id}`, l'anteprima ne dà solo il codice.

### P10 – Cancellazione e anonimizzazione
- Stato: Da fare
- Specifiche: 6.15, 7.8
- Cosa: decisioni di dettaglio (testi delle conferme), poi le due azioni.
- File: `lib/features/anagrafica/`, `test/`, `test_integrazione/casi/`.
- Fatto quando: test su azioni per ruolo, nota obbligatoria, `SCHEDA_CAMBIATA`,
  `PRENOTAZIONE_APERTA`, scheda anonimizzata in sola lettura; `verifica` e `integrazione` passano;
  rilettura; prova a mano.
- Note per riprendere: senza R-7 (sospesa) si anonimizzano solo le schede che si aprono. Dopo il passaggio a
  NON_ATTIVO fatto per annullare una prenotazione si rilegge la scheda: le due azioni vogliono la
  versione esatta.

### P11 – Chiusura della fase
- Stato: Da fare
- Specifiche: —
- Cosa: `README.md` del client (funzioni e prova a mano), piano e tabella delle fasi allineati,
  richieste al backend riportate all'utente, suggerimenti alle Specifiche.
- File: `README.md`, `docs/piani/`.
- Fatto quando: `.\scripts\verifica.ps1` e `.\scripts\integrazione.ps1` passano, compilazione release
  riuscita, prove a mano fatte; merge in `develop` proposto.
- Note per riprendere: —

## Richieste al backend
Non si modificano file del backend da questo piano: l'utente decide se e dove portarle.

| # | Cosa manca o non va | Perché serve al client | Stato |
|---|---|---|---|
| R-5 | L'anteprima dell'unione dà di una collisione di benemerenze solo `soglia_id`, e `/benemerenze/soglie` è di L1 | LIVELLO_2 unisce le schede ma non può sapere quale soglia sta scegliendo: serve `numero_donazioni` nella collisione (P9) | Risolta (28/12/2026): nel README del backend (suo P15) |
| R-6 | I nomi dei gruppi di campi di `scelta_campi` (e di `campi[].gruppo`) stanno solo nel codice | Il client usa solo ciò che è documentato; servono per le etichette e le scelte (P9) | Risolta (28/12/2026): nel README del backend (suo P15) |
| R-7 | Le Specifiche (7.8) permettono di anonimizzare una scheda cancellata o unita, ma `GET /donatori/{id}` risponde 404: il client non ha la `versione` | Senza, il client anonimizza solo le schede che si aprono: le unite seguono la scheda che resta, quelle cancellate restano fuori | Sospesa (28/12/2026): in attesa del parere del legale (C.16) |
| R-9 | `GET /donatori/{id}` dà `idoneo_oggi` e `prima_data_utile` anche a un donatore NON_ATTIVO | La scheda direbbe insieme «Non attivo» e «Idoneo oggi: Sì» (P4, DFE-89) | Risolta (29/12/2026): in `develop` del backend e nel suo README, «Idoneità nella scheda» (D-507) |
| R-10 | `prima_data_utile` della scheda può essere passata, anche prima di un periodo in corso; la risposta non dice quale «oggi» ha usato | La scheda deve dare la prima data utile da oggi in poi e dire a che giorno si riferisce (DFE-90) | Risolta (29/12/2026): in `develop` del backend (D-508); client adeguato |
| R-8 | Il database delle prove di integrazione non ha comuni né ospedali (arrivano con la migrazione) | Senza, comune di nascita e strutture diverse dalla sede non si provano contro il Server vero (P4, P5, P8): basta qualche riga sintetica in `prepara` | Risolta (28/12/2026): nel README del backend (suo P15) |
| R-11 | La migrazione non scrive mai `da_rivedere` | I Requisiti (12.1) dicono che le schede da ricontrollare dopo le decisioni sui casi dubbi portano il segno; il client lo mostra e lo toglie | Sospesa (30/12/2026): da riprendere prima della migrazione definitiva (dopo, l'API permette solo di togliere il segno); all'avvio non si aspettano schede da ricontrollare |

R-9 è fatta (29/12/2026) e il client è adeguato: di un non attivo la scheda non mostra «Prima
data utile» né «Idoneo oggi».

R-10 è in `develop` del backend (D-508, merge riferito dall'utente il 29/12/2026) e il client è
adeguato: `prima_data_utile` parte da oggi, senza
«(può essere già passata)», e i «fino al» si calcolano con il campo `oggi` della scheda; la data a
video resta quella della barra (DFE-90). Il client richiede `oggi`: con un backend senza R-10 la
scheda non si apre.

R-5, R-6 e R-8 sono in `develop` del backend (28/12/2026): R-8 è provata dalle prove di integrazione
di P2 (comuni e ospedali di prova), R-5 e R-6 sono documentate nel suo README.

## Diario
| Data | Passo | Esito | Commit proposto |
|---|---|---|---|
| 28/12/2026 | P1 | Piano di FE-2 scritto: DFE-77 … DFE-88 in proposta, passi P1 … P11, richieste R-5 … R-8. Lette le Specifiche e i Requisiti sull'anagrafica, README e rotte del backend. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): aggiunge il piano di FE-2 sull'anagrafica` |
| 28/12/2026 | P1 | Confermate DFE-77 … DFE-88 e le richieste R-5, R-6, R-8; R-7 e la fase dei premi ancora da decidere. P1 **Fatto**. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni di avvio di FE-2` |
| 28/12/2026 | P1 | R-7 sospesa in attesa del legale (C.16); premi delle benemerenze distribuiti tra FE-3, FE-4 e FE-6; R-5, R-6 e R-8 affidate a una sessione sul backend. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): assegna i premi alle fasi e sospende R-7` |
| 28/12/2026 | P1 | R-5, R-6 e R-8 risolte nel backend e controllate nel suo README. Nessun codice, verifica del client non eseguita (solo documentazione) | `docs(piani): segna risolte le richieste R-5, R-6 e R-8` |
| 28/12/2026 | P2 | Voce «Donatori», colonna con una voce sola per L2, percorsi con pagine provvisorie, `Giorno` e `CampoData`, modelli e repository dei quattro elenchi con il caso di integrazione. `scripts\verifica.ps1` passa (553 test), `scripts\integrazione.ps1` passa (29 prove). Rilettura con un modello più potente fatta. Manca la prova a mano | `feat(anagrafica): aggiunge la voce Donatori, le date senza orario e gli elenchi di valori` |
| 28/12/2026 | P2 | Prova a mano superata (riferita dall'utente): P2 **Fatto**. Solo documentazione, verifica non rieseguita | `docs(piani): chiude il passo P2 di FE-2` |
| 28/12/2026 | P3 | Pagina Donatori con la ricerca (DFE-79), modello, repository e caso di integrazione con donatori sintetici. `scripts\verifica.ps1` passa (579 test), `scripts\integrazione.ps1` passa (34 prove). Rilettura con un modello più potente fatta e corretta. Manca la prova a mano | `feat(anagrafica): aggiunge la ricerca dei donatori` |
| 29/12/2026 | P3 | Suggerimento solo con un carattere scritto (richiesta dell'utente). 65 donatori inventati in `fratres_dev` per la prova a mano. `scripts\verifica.ps1` passa (580 test); integrazione non rieseguita (cambia solo l'interfaccia). Manca la prova a mano | `feat(anagrafica): aggiunge la ricerca dei donatori` |
| 29/12/2026 | P3 | Lo script dei donatori è in `scripts\`. Prova a mano superata (riferita dall'utente): P3 **Fatto**. Verifica non rieseguita dopo (solo script Python e documentazione) | `feat(anagrafica): aggiunge la ricerca dei donatori` |
| 29/12/2026 | P4 | Scheda in lettura (DFE-80) con il caso di integrazione; periodi, donazioni, consensi e avvisi inventati nello script dei donatori. `scripts\verifica.ps1` passa (637 test), `scripts\integrazione.ps1` passa (40 prove). Rilettura con un modello più potente fatta. DFE-89 confermata: si corregge il backend (R-9); manca la prova a mano | `feat(anagrafica): aggiunge la scheda del donatore in lettura` e `chore(scripts): aggiunge la storia ai donatori di prova` |
| 29/12/2026 | P4 | Dalla prova a mano (DFE-90): indisponibilità personale dentro «Stato» e data di oggi nella barra in fondo. `scripts\verifica.ps1` passa (641 test); integrazione non rieseguita (cambia solo l'interfaccia, e l'aspettativa sul non attivo va prima adeguata a R-9) | `feat(anagrafica): aggiunge la scheda del donatore in lettura` |
| 29/12/2026 | P4 | Adeguamento a R-9: ai non attivi la scheda non mostra «Prima data utile» né «Idoneo oggi». `scripts\verifica.ps1` passa (641 test), `scripts\integrazione.ps1` passa (40 prove). Mancano R-10 e la prova a mano | `feat(anagrafica): aggiunge la scheda del donatore in lettura` |
| 29/12/2026 | P4 | Adeguamento a R-10: data utile da oggi e «fino al» sul giorno del Server. `scripts\verifica.ps1` passa (642 test), `scripts\integrazione.ps1` passa (40 prove). Manca la prova a mano | `feat(anagrafica): aggiunge la scheda del donatore in lettura` |
| 29/12/2026 | P4 | Prova a mano superata (riferita dall'utente): P4 **Fatto**. Solo documentazione, verifica non rieseguita | `feat(anagrafica): aggiunge la scheda del donatore in lettura` |
| 29/12/2026 | P5 | Pagina «Nuovo donatore» (DFE-81, DFE-83, DFE-84) con la conferma all'uscita e il caso di integrazione. `scripts\verifica.ps1` passa (673 test), `scripts\integrazione.ps1` passa (45 prove). Rilettura con un modello più potente fatta e corretta. Manca la prova a mano | `feat(anagrafica): aggiunge l'inserimento di un nuovo donatore` |
| 29/12/2026 | P5 | DFE-84 precisata (giorno e mese di una cifra); DFE-91 (voce vuota di «Età fertile») e DFE-92 («X» senza collegamento) in proposta. Solo documentazione, verifica non rieseguita | `feat(anagrafica): aggiunge l'inserimento di un nuovo donatore` |
| 29/12/2026 | P5 | Confermate DFE-92 e DFE-91, quest'ultima con i messaggi dell'utente; codice di DFE-91 da scrivere. Solo documentazione, verifica non rieseguita | `feat(anagrafica): aggiunge l'inserimento di un nuovo donatore` |
| 29/12/2026 | P5 | DFE-91 sviluppata; DFE-92 già nel codice, ora fissata da una prova. `scripts\verifica.ps1` passa (683 test), `scripts\integrazione.ps1` passa (46 prove, con il limite dei 48 anni sul Server vero). Rilettura con un modello più potente fatta e corretta. Manca la prova a mano | `feat(anagrafica): aggiunge l'inserimento di un nuovo donatore` |
| 29/12/2026 | P5 | Dalla prova a mano: errore del comune di nascita che dice come andare avanti, e comuni inventati in `fratres_dev` con lo script dei donatori. `scripts\verifica.ps1` passa (685 test); integrazione non rieseguita (cambiano l'interfaccia e lo script). Prova a mano da completare | `feat(anagrafica): aggiunge l'inserimento di un nuovo donatore` |
| 29/12/2026 | P5 | Prova a mano superata e commit fatto (riferiti dall'utente): P5 **Fatto**. Solo documentazione, verifica non rieseguita | `docs(piani): chiude il passo P5 di FE-2` |
| 29/12/2026 | P6 | Finestre di modifica per sezione, «Cambia stato», «Verifica età fertile» e «Togli il segno», con il caso di integrazione. `scripts\integrazione.ps1` passa (52 prove). Rilettura con un modello più potente fatta e corretta (comune già scritto cambiato da un Invio, esito che restava dopo «Annulla», conferma su «Apri la scheda»): dopo le correzioni `scripts\verifica.ps1` passa (740 test), integrazione non rieseguita (cambiano solo l'interfaccia e le prove dei widget). Manca la prova a mano | `feat(anagrafica): aggiunge la modifica della scheda, dello stato e dei segni` |
| 30/12/2026 | P6 | Dalla prova a mano: l'avviso sull'età fertile che si svuota passa dal testo sotto il campo a un riquadro. Superati gli altri punti. `scripts\verifica.ps1` passa (740 test); integrazione non rieseguita (cambia solo l'interfaccia). Manca il punto 5 | `feat(anagrafica): aggiunge la modifica della scheda, dello stato e dei segni` |
| 30/12/2026 | P6 | Prova a mano superata (riferita dall'utente): P6 **Fatto**. `scripts\integrazione.ps1` passa (52 prove) sul codice finale, dopo `scripts\verifica.ps1` (740 test). Aggiunte la richiesta R-11 e il passo P6-bis con DFE-93 … DFE-95 in proposta | `feat(anagrafica): aggiunge la modifica della scheda, dello stato e dei segni` |
| 30/12/2026 | P6-bis | Commit di P6 fatto (riferito dall'utente). Confermate DFE-93 e DFE-94; per DFE-95 scelta l'alternativa (senza collegamento la «X» chiude subito). Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): conferma le decisioni sulla conferma all'uscita` |
| 30/12/2026 | P6-bis | Domanda di conferma a ogni uscita con «Esci», «X» e Alt+F4 (DFE-93), messaggio su ciò che si perde anche nelle finestre di utenze, codice e nome del PC (DFE-94), senza collegamento invariato (DFE-95). `scripts\verifica.ps1` passa (770 test), `scripts\integrazione.ps1` passa (52 prove). Rilettura con un modello più potente fatta. Manca la prova a mano | `feat(navigazione): chiede conferma a ogni uscita dal gestionale` |
| 30/12/2026 | P6-bis | Prova a mano superata (riferita dall'utente): P6-bis **Fatto**. Il codice di primo accesso resta negli appunti chiudendo l'app con la sua finestra aperta: aggiunti il passo P6-ter e DFE-96 in proposta. Solo documentazione, verifica non rieseguita | `docs(piani): chiude il passo P6-bis di FE-2` |
| 30/12/2026 | P6-ter | Per DFE-96 scelta l'alternativa: la domanda di chiusura avvisa che il codice copiato resta negli appunti. `scripts\verifica.ps1` passa (770 test); integrazione non rieseguita (cambia solo un testo dell'interfaccia). Rilettura con un modello più potente fatta. Manca la prova a mano | `feat(utenze): avvisa alla chiusura che il codice copiato resta negli appunti` |
| 30/12/2026 | — | R-11 sospesa, da riprendere prima della migrazione definitiva. Nessun codice, verifica non eseguita (solo documentazione) | `docs(piani): sospende la richiesta R-11` |
| 30/12/2026 | P6-ter | Su richiesta dell'utente la domanda di chiusura torna alle sue due frasi, senza avviso sugli appunti. Chiarito sul backend che il codice non consegnato resta valido: DFE-96 di nuovo in proposta. `scripts\verifica.ps1` passa (770 test) | `docs(piani): aggiorna la decisione sul codice negli appunti` |
| 30/12/2026 | P6-ter | Confermata DFE-96: prima di chiudere, anche senza collegamento, l'app toglie dagli appunti il codice copiato. Prove che riproducono il difetto, poi corrette. `scripts\verifica.ps1` passa (776 test), `scripts\integrazione.ps1` passa (52 prove). Rilettura con un modello più potente fatta. Manca la prova a mano | `fix(utenze): toglie il codice di primo accesso dagli appunti alla chiusura` |
| 30/12/2026 | P6-ter | Prova a mano superata e commit di P6, P6-bis e P6-ter fatti (riferiti dall'utente): P6-ter **Fatto**. Si riprende da P7. Solo documentazione, verifica non rieseguita | `docs(piani): chiude il passo P6-ter di FE-2` |
