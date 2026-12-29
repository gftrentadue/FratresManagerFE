import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/interfaccia/riquadro_messaggio.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

const _ricerca = 'GET /donatori';
const _troppoCorta = 'Scrivi almeno 2 lettere o una matricola.';
const _nessuno = 'Nessun donatore trovato.';
const _precedente = 'I risultati qui sotto sono della ricerca precedente.';

Risponde _trovati(List<Map<String, Object?>> righe, {bool altri = false}) =>
    Risponde.json(risultatiJson(righe, altri: altri));

Risponde get _anna => _trovati([donatoreJson()]);
Risponde get _bruno => _trovati([donatoreJson(matricola: 13, nome: 'Bruno')]);

Future<(ProviderContainer, ServerPerPercorso)> _entra(
  WidgetTester tester, {
  List<Esito> ricerche = const [],
  String ruolo = 'LIVELLO_1',
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [Risponde.json(rispostaAccesso(ruolo: ruolo))],
    'POST /accesso/uscita': [const Risponde(204, '')],
    _ricerca: ricerche,
    // La scheda che si apre dalle righe.
    'GET /donatori/${idDonatore(12)}': [Risponde.json(schedaJson())],
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  return (c, server);
}

String _percorso(ProviderContainer c) =>
    c.read(routerProvider).routeInformationProvider.value.uri.path;

Finder get _campo => find.widgetWithText(TextField, 'Cerca un donatore');

String _scritto(WidgetTester tester) =>
    tester.widget<TextField>(_campo).controller!.text;

bool _colCursore(WidgetTester tester) =>
    tester.widget<TextField>(_campo).focusNode!.hasFocus;

/// Scrive nel campo e fa passare la pausa e la risposta.
Future<void> _cerca(WidgetTester tester, String testo) async {
  await tester.enterText(_campo, testo);
  await lascia(tester);
}

/// Il testo cercato da ogni richiesta fatta finora.
List<String?> _cercati(ServerPerPercorso server) => [
  for (final r in server.richiesteA(_ricerca)) r.uri.queryParameters['cerca'],
];

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Finder _voce(String etichetta) => find.descendant(
  of: find.byType(NavigationRail),
  matching: find.text(etichetta),
);

void main() {
  testWidgets('all\'ingresso il cursore è nel campo e non si chiede niente', (
    tester,
  ) async {
    final (c, server) = await _entra(tester);

    expect(_percorso(c), percorsoDonatori);
    expect(_colCursore(tester), isTrue);
    expect(find.text(_troppoCorta), findsNothing);
    expect(find.text(_nessuno), findsNothing);
    expect(server.richiesteA(_ricerca), isEmpty);
  });

  testWidgets('il suggerimento c\'è con un carattere solo, lettera o cifra', (
    tester,
  ) async {
    final (_, server) = await _entra(tester, ricerche: [_anna, _bruno]);

    await _cerca(tester, 'p');
    expect(find.text(_troppoCorta), findsOneWidget);
    expect(server.richiesteA(_ricerca), isEmpty);

    await _cerca(tester, 'pr');
    expect(find.text(_troppoCorta), findsNothing);

    // Una cifra è una matricola: si cerca, e il suggerimento resta.
    await _cerca(tester, '7');
    expect(find.text(_troppoCorta), findsOneWidget);
    expect(_cercati(server), ['pr', '7']);

    await _cerca(tester, '');
    expect(find.text(_troppoCorta), findsNothing);
  });

  testWidgets('si cerca dopo la pausa, una volta, con l\'ultimo testo', (
    tester,
  ) async {
    final (_, server) = await _entra(tester, ricerche: [_anna]);

    await tester.enterText(_campo, 'pr');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(_campo, 'pro');
    await tester.pump(const Duration(milliseconds: 200));
    expect(server.richiesteA(_ricerca), isEmpty);

    await lascia(tester);
    expect(_cercati(server), ['pro']);
    expect(find.text('Prova Anna'), findsOneWidget);
  });

  testWidgets('una risposta vecchia non sostituisce quella nuova', (
    tester,
  ) async {
    final vecchia = Completer<Esito>();
    final (_, server) = await _entra(
      tester,
      ricerche: [Attende(vecchia.future), _bruno],
    );

    await _cerca(tester, 'pro');
    await _cerca(tester, 'prov');
    vecchia.complete(_anna);
    await lascia(tester);

    expect(_cercati(server), ['pro', 'prov']);
    expect(find.text('Prova Bruno'), findsOneWidget);
    expect(find.text('Prova Anna'), findsNothing);
  });

  testWidgets('una risposta arrivata durante la pausa è già vecchia', (
    tester,
  ) async {
    final vecchia = Completer<Esito>();
    final (_, _) = await _entra(
      tester,
      ricerche: [Attende(vecchia.future), _bruno],
    );

    await _cerca(tester, 'pro');
    await tester.enterText(_campo, 'prov');
    vecchia.complete(_anna);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Prova Anna'), findsNothing);
    expect(find.text(_nessuno), findsNothing);

    await lascia(tester);
    expect(find.text('Prova Bruno'), findsOneWidget);
  });

  testWidgets('colonne, segni, matricola unita, «altri» e date', (
    tester,
  ) async {
    await _entra(
      tester,
      ricerche: [
        _trovati([
          donatoreJson(matricolaUnita: 3, segno65: true, stato: 'SOSPESO'),
          donatoreJson(
            matricola: 13,
            nome: 'Bruno',
            dataNascita: null,
            telefono: null,
            stato: 'NON_ATTIVO',
          ),
        ], altri: true),
      ],
    );

    await _cerca(tester, '3');

    for (final testo in [
      'Matricola',
      'Cognome e nome',
      'Nato il',
      'Telefono',
      'Stato',
      '12',
      'Prova Anna',
      '05/02/1980',
      '000 1234567',
      'Sospeso',
      'matricola 3 unita nella 12',
      '65 anni',
      'Prova Bruno',
      'data di nascita mancante',
      'Non attivo',
      'Ci sono altri risultati: precisare la ricerca.',
    ]) {
      expect(find.text(testo), findsOneWidget, reason: testo);
    }
  });

  testWidgets('nessun risultato si dice solo dopo la risposta', (tester) async {
    await _entra(tester, ricerche: [_trovati([])]);

    await tester.enterText(_campo, 'zz');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_nessuno), findsNothing);

    await lascia(tester);
    expect(find.text(_nessuno), findsOneWidget);
    expect(find.text('Matricola'), findsNothing);
  });

  testWidgets('con un testo troppo corto spariscono righe e richiesta', (
    tester,
  ) async {
    final (_, server) = await _entra(tester, ricerche: [_anna]);
    await _cerca(tester, 'prova');

    await _cerca(tester, "p'");

    expect(find.text('Prova Anna'), findsNothing);
    expect(find.text(_troppoCorta), findsOneWidget);
    expect(_cercati(server), ['prova']);
  });

  testWidgets('RICERCA_TROPPO_CORTA è un suggerimento, non un errore', (
    tester,
  ) async {
    await _entra(
      tester,
      ricerche: [Risponde.errore(422, 'RICERCA_TROPPO_CORTA')],
    );

    await _cerca(tester, 'øø');

    expect(find.text(_troppoCorta), findsOneWidget);
    expect(find.byType(RiquadroMessaggio), findsNothing);
    expect(find.text(_nessuno), findsNothing);
  });

  testWidgets('senza rete le righe restano, con «Riprova»', (tester) async {
    final (_, server) = await _entra(
      tester,
      ricerche: [_anna, Fallisce.connessione(), _bruno],
    );
    await _cerca(tester, 'prova');

    await _cerca(tester, 'prova b');

    expect(find.byType(RiquadroMessaggio), findsOneWidget);
    expect(find.text('Prova Anna'), findsOneWidget);
    expect(find.text(_precedente), findsOneWidget);
    expect(find.text(_nessuno), findsNothing);

    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Riprova'));

    expect(_cercati(server), ['prova', 'prova b', 'prova b']);
    expect(find.text('Prova Bruno'), findsOneWidget);
    expect(find.text('Prova Anna'), findsNothing);
    expect(find.byType(RiquadroMessaggio), findsNothing);
  });

  testWidgets('senza righe di prima non si parla di ricerca precedente', (
    tester,
  ) async {
    await _entra(tester, ricerche: [_trovati([]), Fallisce.connessione()]);
    await _cerca(tester, 'zz');

    await _cerca(tester, 'zzz');

    expect(find.byType(RiquadroMessaggio), findsOneWidget);
    expect(find.text(_precedente), findsNothing);
    expect(find.text(_nessuno), findsNothing);
  });

  testWidgets(
    'se sotto il cursore arriva un altro donatore, Invio non lo apre',
    (tester) async {
      final inVolo = Completer<Esito>();
      final (c, _) = await _entra(
        tester,
        ricerche: [_anna, Attende(inVolo.future)],
      );
      await _cerca(tester, 'prova');
      await _cerca(tester, 'prova b');

      // Campo, «Nuovo donatore», prima riga: ancora quella di prima.
      await tab(tester);
      await tab(tester);
      inVolo.complete(_bruno);
      await lascia(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await lascia(tester);

      // Né un'altra scheda né «Nuovo donatore»: il cursore è tornato nel campo.
      expect(_percorso(c), percorsoDonatori);
      expect(_colCursore(tester), isTrue);
      expect(find.text('Prova Bruno'), findsOneWidget);
    },
  );

  testWidgets('Invio nel campo cerca subito e non apre una scheda', (
    tester,
  ) async {
    final (c, server) = await _entra(tester, ricerche: [_anna]);

    await tester.enterText(_campo, 'prova');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
    expect(_cercati(server), ['prova']);

    await lascia(tester);
    // Finita la pausa di prima non parte un'altra richiesta.
    expect(_cercati(server), ['prova']);
    expect(_percorso(c), percorsoDonatori);
    expect(_colCursore(tester), isTrue);
  });

  testWidgets('la riga apre la scheda; tornando si rilegge', (tester) async {
    final (c, server) = await _entra(tester, ricerche: [_anna, _bruno]);
    await _cerca(tester, 'prova');

    await _tocca(tester, find.text('Prova Anna'));
    expect(_percorso(c), percorsoScheda(idDonatore(12)));
    expect(server.richiesteA(_ricerca), hasLength(1));

    await _tocca(tester, _voce('Donatori'));

    expect(_percorso(c), percorsoDonatori);
    expect(_cercati(server), ['prova', 'prova']);
    expect(_scritto(tester), 'prova');
    expect(_colCursore(tester), isTrue);
    expect(find.text('Prova Bruno'), findsOneWidget);
  });

  testWidgets('anche con Invio sulla riga, raggiunta con Tab', (tester) async {
    final (c, _) = await _entra(tester, ricerche: [_anna]);
    await _cerca(tester, 'prova');

    // Campo, «Nuovo donatore», prima riga.
    await tab(tester);
    await tab(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await lascia(tester);

    expect(_percorso(c), percorsoScheda(idDonatore(12)));
  });

  testWidgets('passando da «Utenze» testo e risultati restano', (tester) async {
    final rilettura = Completer<Esito>();
    final (_, server) = await _entra(
      tester,
      ricerche: [_anna, Attende(rilettura.future)],
    );
    await _cerca(tester, 'prova');

    await _tocca(tester, _voce('Utenze'));
    await _tocca(tester, _voce('Donatori'));

    // Le righe di prima ci sono già, mentre si rileggono.
    expect(_scritto(tester), 'prova');
    expect(find.text('Prova Anna'), findsOneWidget);
    expect(server.richiesteA(_ricerca), hasLength(2));

    rilettura.complete(_bruno);
    await lascia(tester);
    expect(find.text('Prova Bruno'), findsOneWidget);
  });

  testWidgets('uscendo durante la pausa non parte nessuna ricerca', (
    tester,
  ) async {
    final (_, server) = await _entra(tester);

    await tester.enterText(_campo, 'prova');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Esci'));
    await lascia(tester);

    expect(server.richiesteA(_ricerca), isEmpty);
  });

  testWidgets('dopo l\'uscita testo e risultati non ci sono più', (
    tester,
  ) async {
    final inVolo = Completer<Esito>();
    final (_, server) = await _entra(
      tester,
      ricerche: [_anna, Attende(inVolo.future)],
    );
    await _cerca(tester, 'prova');
    await _cerca(tester, 'prova a');

    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Esci'));
    server.programma(
      'POST /accesso',
      Risponde.json(rispostaAccesso(token: 'altro-token')),
    );
    await accediDalModulo(tester);
    inVolo.complete(_bruno);
    await lascia(tester);

    expect(_scritto(tester), isEmpty);
    expect(find.text('Prova Anna'), findsNothing);
    expect(find.text('Prova Bruno'), findsNothing);
    expect(server.richiesteA(_ricerca), hasLength(2));
  });

  testWidgets('«Nuovo donatore» apre la sua pagina', (tester) async {
    final (c, _) = await _entra(tester);

    await _tocca(tester, find.widgetWithText(FilledButton, 'Nuovo donatore'));

    expect(_percorso(c), percorsoNuovoDonatore);
  });

  testWidgets('anche LIVELLO_2 cerca', (tester) async {
    await _entra(tester, ruolo: 'LIVELLO_2', ricerche: [_anna]);

    await _cerca(tester, 'prova');

    expect(find.text('Prova Anna'), findsOneWidget);
  });

  testWidgets('il campo non accetta più di 100 caratteri', (tester) async {
    final (_, server) = await _entra(tester, ricerche: [_trovati([])]);

    await _cerca(tester, 'a' * 130);

    expect(_cercati(server), ['a' * 100]);
  });

  testWidgets('a 150 % in 1280×720 ci sta tutto', (tester) async {
    await _entra(
      tester,
      altri: {
        'PUT /accesso/scala-testo': [const Risponde(204, '')],
      },
      ricerche: [
        _trovati([
          for (var i = 1; i <= 50; i++)
            donatoreJson(
              matricola: i,
              cognome: 'Cognomemoltolungodiprova',
              nome: 'Annamaria Francesca',
              matricolaUnita: i == 1 ? 3000 : null,
              segno65: true,
              dataNascita: i == 2 ? null : '1958-12-31',
              stato: 'NON_ATTIVO',
            ),
        ], altri: true),
      ],
    );
    await a150(tester);

    await _cerca(tester, 'cognome');

    expect(tester.takeException(), isNull);
    expect(_campo, findsOneWidget);
    expect(find.text('matricola 3000 unita nella 1'), findsOneWidget);
  });
}
