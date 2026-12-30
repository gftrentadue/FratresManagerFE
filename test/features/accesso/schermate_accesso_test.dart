import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';
import 'package:fratres_manager/features/accesso/dati/servizio_accesso.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import 'prova_app.dart';

void main() {
  const login = 'POST /accesso';
  const primo = 'POST /accesso/primo';
  const uscita = 'POST /accesso/uscita';

  ServerPerPercorso server([Map<String, List<Esito>> esiti = const {}]) =>
      ServerPerPercorso(esiti);

  String? percorsoAttuale(ProviderContainer c) =>
      c.read(routerProvider).state.matchedLocation;

  group('avvio e protezione delle pagine (DFE-38)', () {
    testWidgets('all\'avvio si vede solo il login', (tester) async {
      final c = await apriApp(tester, server());

      expect(find.text('Accesso'), findsOneWidget);
      expect(campoNomeUtente(), findsOneWidget);
      expect(campoPassword(), findsOneWidget);
      expect(paginaProtetta(), findsNothing);
      expect(percorsoAttuale(c), '/accesso');
    });

    testWidgets('il login riuscito apre la pagina protetta con nome e ruolo', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso(ruolo: 'LIVELLO_3'))],
      });
      final c = await apriApp(tester, s);

      await accediDalModulo(tester);

      expect(percorsoAttuale(c), '/');
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.text('Livello 3'), findsOneWidget);
      expect(
        find.text('Nessuna funzione disponibile in questa versione'),
        findsOneWidget,
      );
      expect(find.text('Accesso'), findsNothing);
      expect(c.read(sessioneProvider)?.ruolo.codice, 'LIVELLO_3');
    });

    testWidgets('con la sessione, il login e il primo accesso non si aprono', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
      });
      final c = await apriApp(tester, s);
      await accediDalModulo(tester);

      c.read(routerProvider).go('/accesso');
      await lascia(tester);
      expect(percorsoAttuale(c), '/donatori');

      c.read(routerProvider).go('/accesso/primo');
      await lascia(tester);
      expect(percorsoAttuale(c), '/donatori');
    });

    testWidgets('/accesso/primo senza un primo accesso in corso torna al '
        'login', (tester) async {
      final c = await apriApp(tester, server());

      c.read(routerProvider).go('/accesso/primo');
      await lascia(tester);

      expect(percorsoAttuale(c), '/accesso');
      expect(find.text('Primo accesso'), findsNothing);
    });

    test('destinazione(): la tabella dei reindirizzamenti', () {
      String? vai(String dove, {Ruolo? ruolo, bool primo = false}) =>
          destinazione(dove: dove, ruolo: ruolo, primoAccessoInCorso: primo);

      expect(vai('/'), '/accesso');
      expect(vai('/accesso'), isNull);
      expect(vai('/accesso/primo'), '/accesso');
      expect(vai('/', primo: true), '/accesso/primo');
      expect(vai('/accesso', primo: true), '/accesso/primo');
      expect(vai('/accesso/primo', primo: true), isNull);
      expect(vai('/non-esiste'), '/accesso');
      expect(vai('/utenze'), '/accesso', reason: 'senza sessione');

      // Con la sessione: solo le pagine del ruolo, il resto va alla prima
      // voce, senza catene di reindirizzamenti (DFE-51).
      for (final ruolo in [Ruolo.livello1, Ruolo.amministratoreSistema]) {
        expect(vai('/donatori', ruolo: ruolo), isNull);
        expect(vai('/utenze', ruolo: ruolo), isNull);
        expect(vai('/registro', ruolo: ruolo), isNull);
        expect(vai('/', ruolo: ruolo), '/donatori');
        expect(vai('/accesso', ruolo: ruolo), '/donatori');
        expect(vai('/accesso/primo', ruolo: ruolo), '/donatori');
        expect(vai('/non-esiste', ruolo: ruolo), '/donatori');
      }
      expect(vai('/dispositivi', ruolo: Ruolo.amministratoreSistema), isNull);
      expect(vai('/dispositivi', ruolo: Ruolo.livello1), '/donatori');

      // Le sottopagine di «Donatori», di un solo livello (DFE-78).
      for (final ruolo in [
        Ruolo.livello1,
        Ruolo.livello2,
        Ruolo.amministratoreSistema,
      ]) {
        expect(vai('/donatori/nuovo', ruolo: ruolo), isNull);
        expect(vai('/donatori/abc-123', ruolo: ruolo), isNull);
        expect(vai('/donatori/', ruolo: ruolo), '/donatori');
        expect(vai('/donatori/abc/altro', ruolo: ruolo), '/donatori');
        expect(vai('/donatori-altro', ruolo: ruolo), '/donatori');
      }
      // Le altre voci non hanno sottopagine.
      expect(vai('/utenze/abc', ruolo: Ruolo.livello1), '/donatori');

      expect(vai('/', ruolo: Ruolo.livello2), '/donatori');
      expect(vai('/utenze', ruolo: Ruolo.livello2), '/donatori');
      expect(vai('/registro', ruolo: Ruolo.livello2), '/donatori');
      expect(vai('/dispositivi', ruolo: Ruolo.livello2), '/donatori');
      expect(vai('/accesso', ruolo: Ruolo.livello2), '/donatori');
      expect(vai('/non-esiste', ruolo: Ruolo.livello2), '/donatori');

      expect(vai('/', ruolo: Ruolo.livello3), isNull);
      for (final dove in [
        '/donatori',
        '/donatori/abc-123',
        '/utenze',
        '/registro',
        '/dispositivi',
        '/accesso',
        '/non-esiste',
      ]) {
        expect(vai(dove, ruolo: Ruolo.livello3), '/', reason: dove);
      }
    });
  });

  group('modulo di login (DFE-43)', () {
    testWidgets('campi vuoti: messaggi nel modulo e nessuna richiesta', (
      tester,
    ) async {
      final s = server();
      await apriApp(tester, s);

      await tester.tap(pulsanteAccedi());
      await lascia(tester);

      expect(find.text('Scrivere il nome utente.'), findsOneWidget);
      expect(find.text('Scrivere la password.'), findsOneWidget);
      expect(s.richiesteA(login), isEmpty);
    });

    testWidgets('Invio nella password invia il modulo, Invio nel nome passa '
        'alla password', (tester) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
      });
      final c = await apriApp(tester, s);
      await scrivi(tester, campoNomeUtente(), '  mario.rossi ');
      await scrivi(tester, campoPassword(), passwordDiProva);

      await tester.tap(campoNomeUtente());
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(haIlFocus(tester, campoPassword()), isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await lascia(tester);

      final corpo = s.richiesteA(login).single.corpo! as Map<String, Object?>;
      expect(corpo['nome_utente'], 'mario.rossi', reason: 'senza gli spazi');
      expect(corpo['password'], passwordDiProva);
      expect(percorsoAttuale(c), '/donatori');
    });

    testWidgets('la password è nascosta, senza correzioni né suggerimenti', (
      tester,
    ) async {
      await apriApp(tester, server());

      final campo = tester.widget<EditableText>(
        find.descendant(
          of: campoPassword(),
          matching: find.byType(EditableText),
        ),
      );

      expect(campo.obscureText, isTrue);
      expect(campo.autocorrect, isFalse);
      expect(campo.enableSuggestions, isFalse);
    });

    testWidgets('«Mostra password» scopre e nasconde, ed è raggiungibile con '
        'Tab', (tester) async {
      await apriApp(tester, server());
      bool nascosta() => tester
          .widget<EditableText>(
            find.descendant(
              of: campoPassword(),
              matching: find.byType(EditableText),
            ),
          )
          .obscureText;
      expect(find.byTooltip('Mostra password'), findsOneWidget);

      await tester.tap(find.byTooltip('Mostra password'));
      await tester.pump();
      expect(nascosta(), isFalse);
      expect(find.byTooltip('Nascondi password'), findsOneWidget);

      await tester.tap(find.byTooltip('Nascondi password'));
      await tester.pump();
      expect(nascosta(), isTrue);

      // Tab dal campo password arriva al pulsante.
      await tester.tap(campoPassword());
      await tester.pump();
      await tab(tester);
      final contesto = FocusManager.instance.primaryFocus!.context!;
      expect(contesto.findAncestorWidgetOfExactType<IconButton>(), isNotNull);
    });

    testWidgets('la password torna nascosta anche se il modulo è incompleto', (
      tester,
    ) async {
      await apriApp(tester, server());
      await scrivi(tester, campoPassword(), passwordDiProva);
      await tester.tap(find.byTooltip('Mostra password'));
      await tester.pump();

      await tester.tap(pulsanteAccedi());
      await lascia(tester);

      expect(find.text('Scrivere il nome utente.'), findsOneWidget);
      expect(find.byTooltip('Mostra password'), findsOneWidget);
    });

    testWidgets('al momento dell\'invio la password torna nascosta', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.errore(401, 'CREDENZIALI_NON_VALIDE')],
      });
      await apriApp(tester, s);
      await scrivi(tester, campoNomeUtente(), 'mario.rossi');
      await scrivi(tester, campoPassword(), passwordDiProva);
      await tester.tap(find.byTooltip('Mostra password'));
      await tester.pump();

      await tester.tap(pulsanteAccedi());
      await lascia(tester);

      expect(find.byTooltip('Mostra password'), findsOneWidget);
    });

    testWidgets('credenziali errate: messaggio del Server, nome rimasto, '
        'password svuotata e fuoco sulla password', (tester) async {
      final s = server({
        login: [
          Risponde.errore(
            401,
            'CREDENZIALI_NON_VALIDE',
            messaggio: 'Nome utente, password o codice non corretti.',
          ),
        ],
      });
      final c = await apriApp(tester, s);

      await accediDalModulo(tester);

      expect(
        find.text('Nome utente, password o codice non corretti.'),
        findsOneWidget,
      );
      expect(percorsoAttuale(c), '/accesso');
      final testi = testiVisibili(tester);
      expect(testi, contains('mario.rossi'));
      expect(testi.where((t) => t.contains(passwordDiProva)), isEmpty);
      expect(haIlFocus(tester, campoPassword()), isTrue);
    });

    for (final (stato, codice, testo) in [
      (423, 'UTENZA_BLOCCATA', 'Utenza bloccata. Riprovare tra 5 min.'),
      (403, 'DISPOSITIVO_REVOCATO', 'Da questo PC non si può accedere.'),
      (403, 'UTENZA_DISATTIVATA', 'Questa utenza è disattivata.'),
      (500, 'ERRORE_INTERNO', 'Errore interno del Server.'),
    ]) {
      testWidgets('$codice: si legge il messaggio del Server', (tester) async {
        final s = server({
          login: [Risponde.errore(stato, codice, messaggio: testo)],
        });
        await apriApp(tester, s);

        await accediDalModulo(tester);

        expect(find.text(testo), findsOneWidget);
        expect(find.text('Accesso'), findsOneWidget);
        // Senza token non esiste «sessione terminata».
        expect(find.textContaining('sessione è terminata'), findsNothing);
      });
    }

    testWidgets('senza rete si legge il testo di rete', (tester) async {
      final s = server({
        login: [Fallisce.connessione()],
      });
      await apriApp(tester, s);

      await accediDalModulo(tester);

      expect(
        find.textContaining('Non riesco a raggiungere il Server'),
        findsOneWidget,
      );
    });

    testWidgets('il pulsante si disattiva durante la richiesta e Invio non '
        'la ripete', (tester) async {
      final risposta = Completer<Esito>();
      final s = server({
        login: [Attende(risposta.future)],
      });
      await apriApp(tester, s);
      await scrivi(tester, campoNomeUtente(), 'mario.rossi');
      await scrivi(tester, campoPassword(), passwordDiProva);

      await tester.tap(pulsanteAccedi());
      await tester.pump();
      expect(find.text('Accesso in corso…'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await lascia(tester);
      risposta.complete(Risponde.json(rispostaAccesso()));
      await lascia(tester);

      expect(s.richiesteA(login), hasLength(1));
    });

    testWidgets('nome e password hanno un limite di lunghezza', (tester) async {
      await apriApp(tester, server());

      await scrivi(tester, campoNomeUtente(), 'a' * 150);
      await scrivi(tester, campoPassword(), 'b' * 300);

      final testi = testiVisibili(tester);
      expect(testi.where((t) => t == 'a' * 100), hasLength(1));
      expect(testi.where((t) => t == 'b' * 200), hasLength(1));
    });

    testWidgets('la password non compare in nessun testo, né dopo l\'errore '
        'né dopo l\'accesso', (tester) async {
      final s = server({
        login: [
          Risponde.errore(401, 'CREDENZIALI_NON_VALIDE'),
          Risponde.json(rispostaAccesso()),
        ],
      });
      await apriApp(tester, s);

      await accediDalModulo(tester);
      expect(
        testiVisibili(tester).where((t) => t.contains(passwordDiProva)),
        isEmpty,
      );

      await accediDalModulo(tester);
      expect(
        testiVisibili(tester).where((t) => t.contains(passwordDiProva)),
        isEmpty,
      );
    });

    testWidgets('quando il collegamento ritorna il fuoco va al nome utente', (
      tester,
    ) async {
      final s = server({
        'GET /stato': [Fallisce.connessione()],
      });
      final c = await apriApp(tester, s);
      expect(c.read(connessioneProvider).coperto, isTrue);
      expect(haIlFocus(tester, campoNomeUtente()), isFalse);

      await avanza(tester, const Duration(seconds: 6));
      expect(c.read(connessioneProvider), const Collegato());

      expect(haIlFocus(tester, campoNomeUtente()), isTrue);
    });
  });

  group('primo accesso (DFE-40)', () {
    Future<ServerPerPercorso> arrivaAlPrimoAccesso(
      WidgetTester tester,
      List<Esito> esitiPrimo,
    ) async {
      final s = server({
        login: [Risponde.errore(409, 'PRIMO_ACCESSO_RICHIESTO')],
        primo: esitiPrimo,
      });
      await apriApp(tester, s);
      await accediDalModulo(tester, password: 'Ab3dEf9h');
      return s;
    }

    Finder nuova() => find.widgetWithText(TextFormField, 'Nuova password');
    Finder conferma() =>
        find.widgetWithText(TextFormField, 'Conferma password');
    Finder salva() =>
        find.widgetWithText(FilledButton, 'Salva la password e accedi');

    testWidgets('il 409 apre la scelta della password, senza mostrare il '
        'codice', (tester) async {
      await arrivaAlPrimoAccesso(tester, []);

      expect(find.text('Primo accesso'), findsOneWidget);
      expect(find.textContaining('mario.rossi'), findsOneWidget);
      expect(nuova(), findsOneWidget);
      expect(conferma(), findsOneWidget);
      expect(
        testiVisibili(tester).where((t) => t.contains('Ab3dEf9h')),
        isEmpty,
      );
    });

    testWidgets('la nuova password ha già il fuoco: si scrive subito', (
      tester,
    ) async {
      await arrivaAlPrimoAccesso(tester, []);

      expect(haIlFocus(tester, nuova()), isTrue);
    });

    testWidgets('scelta la password si entra senza un secondo login', (
      tester,
    ) async {
      final s = await arrivaAlPrimoAccesso(tester, [
        Risponde.json(rispostaAccesso(token: 'nuovo')),
      ]);
      await scrivi(tester, nuova(), 'Nuova-pw-1');
      await scrivi(tester, conferma(), 'Nuova-pw-1');

      await tester.tap(salva());
      await lascia(tester);

      expect(s.richiesteA(primo).single.corpo, {
        'nome_utente': 'mario.rossi',
        'codice': 'Ab3dEf9h',
        'password': 'Nuova-pw-1',
        'conferma_password': 'Nuova-pw-1',
        'nome_dispositivo': 'PC-PROVA',
      });
      expect(s.richiesteA(login), hasLength(1));
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets('PASSWORD_DIVERSE si legge sotto la conferma, '
        'PASSWORD_NON_VALIDA sotto la password', (tester) async {
      await arrivaAlPrimoAccesso(tester, [
        Risponde.errore(
          422,
          'PASSWORD_DIVERSE',
          messaggio: 'Le due password non coincidono.',
        ),
        Risponde.errore(
          422,
          'PASSWORD_NON_VALIDA',
          messaggio: 'La password deve avere almeno 8 caratteri.',
        ),
      ]);
      await scrivi(tester, nuova(), 'Nuova-pw-1');
      await scrivi(tester, conferma(), 'Nuova-pw-2');
      await tester.tap(salva());
      await lascia(tester);

      expect(find.text('Le due password non coincidono.'), findsOneWidget);
      expect(find.text('Primo accesso'), findsOneWidget);
      expect(haIlFocus(tester, nuova()), isTrue);
      expect(
        testiVisibili(tester).where((t) => t.contains('Nuova-pw')),
        isEmpty,
        reason: 'i campi si svuotano dopo l\'esito',
      );

      await scrivi(tester, nuova(), 'debole');
      await scrivi(tester, conferma(), 'debole');
      await tester.tap(salva());
      await lascia(tester);

      expect(
        find.text('La password deve avere almeno 8 caratteri.'),
        findsOneWidget,
      );
      expect(find.text('Le due password non coincidono.'), findsNothing);
    });

    testWidgets('campi vuoti: messaggi nel modulo e nessuna richiesta', (
      tester,
    ) async {
      final s = await arrivaAlPrimoAccesso(tester, []);

      await tester.tap(salva());
      await lascia(tester);

      expect(find.text('Scrivere la password.'), findsOneWidget);
      expect(find.text('Ripetere la password.'), findsOneWidget);
      expect(s.richiesteA(primo), isEmpty);
    });

    testWidgets('un codice rifiutato riporta al login con il messaggio', (
      tester,
    ) async {
      await arrivaAlPrimoAccesso(tester, [
        Risponde.errore(
          401,
          'CREDENZIALI_NON_VALIDE',
          messaggio: 'Nome utente, password o codice non corretti.',
        ),
      ]);
      await scrivi(tester, nuova(), 'Nuova-pw-1');
      await scrivi(tester, conferma(), 'Nuova-pw-1');

      await tester.tap(salva());
      await lascia(tester);

      expect(find.text('Accesso'), findsOneWidget);
      expect(find.text('Primo accesso'), findsNothing);
      expect(
        find.text('Nome utente, password o codice non corretti.'),
        findsOneWidget,
      );
    });

    testWidgets('«Indietro» torna al login e scarta il codice', (tester) async {
      await arrivaAlPrimoAccesso(tester, []);
      final c = ProviderScope.containerOf(tester.element(find.byType(App)));

      await tester.tap(find.widgetWithText(TextButton, 'Indietro'));
      await lascia(tester);

      expect(find.text('Accesso'), findsOneWidget);
      expect(c.read(primoAccessoProvider), isNull);
    });

    testWidgets('«Mostra password» c\'è su entrambi i campi', (tester) async {
      await arrivaAlPrimoAccesso(tester, []);

      expect(find.byTooltip('Mostra password'), findsNWidgets(2));
    });
  });

  group('uscita e sessione finita (DFE-39, DFE-41)', () {
    testWidgets('con la sessione, un indirizzo sconosciuto porta alla pagina '
        'principale', (tester) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
      });
      final c = await apriApp(tester, s);
      await accediDalModulo(tester);

      c.read(routerProvider).go('/non-esiste');
      await lascia(tester);

      expect(percorsoAttuale(c), '/donatori');
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets(
      '«Esci» porta al login e le pagine protette non si aprono più',
      (tester) async {
        final s = server({
          login: [Risponde.json(rispostaAccesso(token: 'abc'))],
          uscita: [const Risponde(204, '')],
        });
        final c = await apriApp(tester, s);
        await accediDalModulo(tester);

        await esciConfermando(tester);
        await lascia(tester);

        expect(find.text('Accesso'), findsOneWidget);
        expect(percorsoAttuale(c), '/accesso');
        expect(
          s.richiesteA(uscita).single.intestazione('Authorization'),
          'Bearer abc',
        );
        expect(find.textContaining('sessione è terminata'), findsNothing);

        c.read(routerProvider).go('/');
        await lascia(tester);
        expect(percorsoAttuale(c), '/accesso');
        expect(paginaProtetta(), findsNothing);
      },
    );

    testWidgets('«Esci» con il Server spento porta lo stesso al login, senza '
        'errori', (tester) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
        uscita: [Fallisce.connessione()],
      });
      await apriApp(tester, s);
      await accediDalModulo(tester);

      await esciConfermando(tester);
      await lascia(tester);

      expect(find.text('Accesso'), findsOneWidget);
      expect(find.textContaining('raggiungere il Server'), findsNothing);
    });

    testWidgets('se il Server chiude la sessione, il login dice perché', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso(token: 'abc'))],
        'GET /registro': [
          Risponde.errore(
            403,
            'DISPOSITIVO_REVOCATO',
            messaggio: 'Da questo PC non si può accedere.',
          ),
        ],
      });
      final c = await apriApp(tester, s);
      await accediDalModulo(tester);

      // Una richiesta qualsiasi, fatta a mano.
      final fallita = expectLater(
        c
            .read(clientApiProvider)
            .chiedi<Object?>('GET', '/registro', converti: (j) => j),
        throwsA(anything),
      );
      await lascia(tester);
      await fallita;

      expect(find.text('Accesso'), findsOneWidget);
      expect(
        find.text('La sessione è terminata: Da questo PC non si può accedere.'),
        findsOneWidget,
      );
      expect(percorsoAttuale(c), '/accesso');
    });

    testWidgets('il motivo sparisce al tentativo seguente', (tester) async {
      final s = server({
        login: [Risponde.errore(401, 'CREDENZIALI_NON_VALIDE')],
      });
      final c = await apriApp(tester, s);
      c.read(motivoFineSessioneProvider.notifier).imposta('Disattivata.');
      await tester.pump();
      expect(find.textContaining('La sessione è terminata'), findsOneWidget);

      await accediDalModulo(tester);

      expect(find.textContaining('La sessione è terminata'), findsNothing);
    });
  });

  group('chiusura della finestra (DFE-42)', () {
    testWidgets('con sessione e collegamento fa l\'uscita prima di chiudere', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso(token: 'abc'))],
        uscita: [const Risponde(204, '')],
      });
      final c = await apriApp(tester, s);
      await accediDalModulo(tester);
      expect(c.read(connessioneProvider), const Collegato());

      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);

      expect(await risposta, AppExitResponse.exit);
      expect(
        s.richiesteA(uscita).single.intestazione('Authorization'),
        'Bearer abc',
      );
      expect(c.read(sessioneProvider), isNull);
    });

    testWidgets('se il Server non risponde, aspetta al massimo 3 secondi', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
        uscita: [Attende(Completer<Esito>().future)],
      });
      await apriApp(tester, s);
      await accediDalModulo(tester);

      var chiusa = false;
      unawaited(
        WidgetsBinding.instance.handleRequestAppExit().then(
          (_) => chiusa = true,
        ),
      );
      await confermaDomanda(tester, 'Chiudi');
      await avanza(tester, const Duration(milliseconds: 1500));
      expect(chiusa, isFalse, reason: 'prima dei 3 secondi aspetta');

      await avanza(tester, const Duration(milliseconds: 2500));
      expect(chiusa, isTrue, reason: 'dopo i 3 secondi lascia chiudere');
      expect(limiteUscita, const Duration(seconds: 3));
    });

    testWidgets('senza sessione chiude senza chiamare il Server', (
      tester,
    ) async {
      final s = server();
      await apriApp(tester, s);

      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);

      expect(await risposta, AppExitResponse.exit);
      expect(s.richiesteA(uscita), isEmpty);
    });

    testWidgets('con il Server non raggiungibile chiude subito', (
      tester,
    ) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso())],
        'GET /stato': [
          Risponde.json({'versione': '0', 'database': 'ok'}),
          Fallisce.connessione(),
          Fallisce.connessione(),
        ],
      });
      final c = await apriApp(tester, s);
      await accediDalModulo(tester);
      await avanza(tester, const Duration(seconds: 9));
      expect(c.read(connessioneProvider).coperto, isTrue);

      final risposta = await WidgetsBinding.instance.handleRequestAppExit();

      expect(risposta, AppExitResponse.exit);
      expect(s.richiesteA(uscita), isEmpty);
    });
  });

  group('scala del testo a 150 % (DFE-11)', () {
    // La scala 150 % deve essere davvero applicata, o la prova non dice nulla.
    void verificaScala(WidgetTester tester) {
      final scala = MediaQuery.textScalerOf(
        tester.element(find.byType(Scaffold).first),
      );
      expect(scala.scale(10), 15);
    }

    testWidgets('il login, con due messaggi, sta senza overflow', (
      tester,
    ) async {
      final c = await apriApp(tester, server());
      await a150(tester);
      c
          .read(motivoFineSessioneProvider.notifier)
          .imposta('Messaggio lungo di prova. ' * 12);
      await tester.pump();
      await tester.ensureVisible(pulsanteAccedi());
      await tester.tap(pulsanteAccedi());
      await lascia(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Scrivere il nome utente.'), findsOneWidget);
      expect(find.textContaining('La sessione è terminata'), findsOneWidget);
      verificaScala(tester);
    });

    testWidgets('il primo accesso, con errori sotto i campi, sta senza '
        'overflow', (tester) async {
      final s = server({
        login: [Risponde.errore(409, 'PRIMO_ACCESSO_RICHIESTO')],
        primo: [
          Risponde.errore(
            422,
            'PASSWORD_NON_VALIDA',
            messaggio: 'La password non va bene. ' * 8,
          ),
        ],
      });
      await apriApp(tester, s, dimensione: const Size(1280, 720));
      await a150(tester);
      await accediDalModulo(tester, password: 'Ab3dEf9h');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nuova password'),
        'debole',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Conferma password'),
        'debole',
      );
      final salva = find.widgetWithText(
        FilledButton,
        'Salva la password e accedi',
      );
      await tester.ensureVisible(salva);
      await tester.tap(salva);
      await lascia(tester);

      expect(tester.takeException(), isNull);
      expect(find.textContaining('La password non va bene.'), findsOneWidget);
      verificaScala(tester);
    });

    testWidgets('la pagina protetta sta senza overflow, con la scala 150 % '
        'ricevuta dal Server', (tester) async {
      final s = server({
        login: [Risponde.json(rispostaAccesso(scalaTesto: 150))],
      });
      await apriApp(tester, s);
      await accediDalModulo(tester);

      expect(tester.takeException(), isNull);
      expect(paginaProtetta(), findsOneWidget);
      verificaScala(tester);
    });
  });

  testWidgets('il router non si ricrea a ogni accesso', (tester) async {
    final s = server({
      login: [Risponde.json(rispostaAccesso())],
      uscita: [const Risponde(204, '')],
    });
    final c = await apriApp(tester, s);
    final prima = c.read(routerProvider);

    await accediDalModulo(tester);
    await esciConfermando(tester);
    await lascia(tester);

    expect(identical(c.read(routerProvider), prima), isTrue);
    expect(prima, isA<GoRouter>());
    expect(c.read(sessioneProvider), isNull);
    expect(sessioneProva().nomeUtente, isNotEmpty);
  });
}
