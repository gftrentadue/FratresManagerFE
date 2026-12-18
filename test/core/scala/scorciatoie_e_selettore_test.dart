import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';
import 'package:fratres_manager/core/scala/servizio_scala.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../../sessione_prova.dart';
import '../api/server_finto.dart';

class _ConnessioneNonRaggiungibile extends ServizioConnessione {
  @override
  StatoConnessione build() => const NonCollegato(
    motivo: MotivoNonCollegato.serverNonRaggiungibile,
    messaggio: 'Non raggiungibile.',
  );

  @override
  Future<void> riprovaOra() async {}
}

void main() {
  ServerPerPercorso server() => ServerPerPercorso({
    'POST /accesso': [Risponde.json(rispostaAccesso())],
  });

  int scalaDi(ProviderContainer c) => c.read(scalaTestoProvider);

  Finder pulsante(String chiave) => find.byKey(ValueKey(chiave));

  bool attivo(WidgetTester tester, String chiave) =>
      tester.widget<IconButton>(pulsante(chiave)).onPressed != null;

  group('scorciatoie da tastiera (DFE-48)', () {
    testWidgets('Ctrl + e Ctrl − salgono e scendono di un livello, e si '
        'fermano agli estremi', (tester) async {
      final c = await apriApp(tester, server());

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd);
      expect(scalaDi(c), 115);
      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd, volte: 5);
      expect(scalaDi(c), 150);
      await premiScorciatoia(tester, LogicalKeyboardKey.numpadSubtract);
      expect(scalaDi(c), 130);
      await premiScorciatoia(
        tester,
        LogicalKeyboardKey.numpadSubtract,
        volte: 5,
      );
      expect(scalaDi(c), 85);
    });

    testWidgets('anche i tasti della tastiera principale', (tester) async {
      final c = await apriApp(tester, server());

      await premiScorciatoia(tester, LogicalKeyboardKey.equal);
      expect(scalaDi(c), 115);
      await premiScorciatoia(tester, LogicalKeyboardKey.minus, volte: 2);
      expect(scalaDi(c), 85);
    });

    testWidgets('Ctrl 0 torna a 100 %', (tester) async {
      final c = await apriApp(tester, server());
      await a150(tester);
      expect(scalaDi(c), 150);

      await premiScorciatoia(tester, LogicalKeyboardKey.digit0);

      expect(scalaDi(c), 100);
    });

    testWidgets('Ctrl 0 del tastierino numerico torna a 100 %', (tester) async {
      final c = await apriApp(tester, server());
      await a150(tester);

      await premiScorciatoia(tester, LogicalKeyboardKey.numpad0);

      expect(scalaDi(c), 100);
    });

    testWidgets('senza Ctrl non succede niente', (tester) async {
      final c = await apriApp(tester, server());

      await tester.sendKeyEvent(LogicalKeyboardKey.numpadAdd);
      await tester.pump();

      expect(scalaDi(c), 100);
    });

    testWidgets('con Alt premuto (AltGr) non succede niente', (tester) async {
      final c = await apriApp(tester, server());

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altRight);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(scalaDi(c), 100);
    });

    testWidgets('tenere premuto il tasto non fa salire più di un livello', (
      tester,
    ) async {
      final c = await apriApp(tester, server());

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.numpadAdd);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(scalaDi(c), 115);
    });

    testWidgets('funziona anche con il campo di testo in primo piano', (
      tester,
    ) async {
      final c = await apriApp(tester, server());
      await tester.tap(campoNomeUtente());
      await tester.pump();
      await scrivi(tester, campoNomeUtente(), 'mario');

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd);

      expect(scalaDi(c), 115);
      expect(testiVisibili(tester), contains('mario'));
    });

    testWidgets('funziona anche sotto la copertura del collegamento', (
      tester,
    ) async {
      final c = await apriApp(
        tester,
        server(),
        sostituzioni: [
          connessioneProvider.overrideWith(_ConnessioneNonRaggiungibile.new),
        ],
      );
      expect(find.text('Riprova ora'), findsOneWidget);

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd);

      expect(scalaDi(c), 115);
    });
  });

  group('selettore nella barra (DFE-49)', () {
    testWidgets('si vede già al login, a 100 %', (tester) async {
      await apriApp(tester, server());

      expect(find.text('Testo 100 %'), findsOneWidget);
      expect(pulsante('scala-riduci'), findsOneWidget);
      expect(pulsante('scala-ingrandisci'), findsOneWidget);
    });

    testWidgets('A+ e A− cambiano livello e l\'etichetta', (tester) async {
      final c = await apriApp(tester, server());

      await tester.tap(pulsante('scala-ingrandisci'));
      await tester.pump();
      expect(scalaDi(c), 115);
      expect(find.text('Testo 115 %'), findsOneWidget);

      await tester.tap(pulsante('scala-riduci'));
      await tester.tap(pulsante('scala-riduci'));
      await tester.pump();
      expect(find.text('Testo 85 %'), findsOneWidget);
    });

    testWidgets('A− è spento a 85 % e A+ a 150 %', (tester) async {
      await apriApp(tester, server());

      await premiScorciatoia(
        tester,
        LogicalKeyboardKey.numpadSubtract,
        volte: 3,
      );
      expect(attivo(tester, 'scala-riduci'), isFalse);
      expect(attivo(tester, 'scala-ingrandisci'), isTrue);

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd, volte: 5);
      expect(attivo(tester, 'scala-ingrandisci'), isFalse);
      expect(attivo(tester, 'scala-riduci'), isTrue);
    });

    testWidgets('quando un pulsante si spegne, il focus passa all\'altro', (
      tester,
    ) async {
      final c = await apriApp(tester, server());
      bool focus(String chiave) =>
          tester.widget<IconButton>(pulsante(chiave)).focusNode!.hasFocus;

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd, volte: 2);
      expect(scalaDi(c), 130);
      await tester.tap(pulsante('scala-ingrandisci'));
      await tester.pump();

      expect(scalaDi(c), 150);
      expect(attivo(tester, 'scala-ingrandisci'), isFalse);
      expect(focus('scala-riduci'), isTrue, reason: 'A+ è spento: focus su A−');

      await premiScorciatoia(
        tester,
        LogicalKeyboardKey.numpadSubtract,
        volte: 2,
      );
      expect(scalaDi(c), 115);
      await tester.tap(pulsante('scala-riduci'));
      await tester.pump();
      await tester.tap(pulsante('scala-riduci'));
      await tester.pump();

      expect(scalaDi(c), 85);
      expect(attivo(tester, 'scala-riduci'), isFalse);
      expect(focus('scala-ingrandisci'), isTrue);
    });

    testWidgets('ha le etichette per i lettori di schermo', (tester) async {
      final maniglia = tester.ensureSemantics();
      await apriApp(tester, server());

      expect(find.bySemanticsLabel('Riduci il testo (Ctrl −)'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Ingrandisci il testo (Ctrl +)'),
        findsOneWidget,
      );
      maniglia.dispose();
    });

    testWidgets('si usa anche sotto la copertura del collegamento', (
      tester,
    ) async {
      final c = await apriApp(
        tester,
        server(),
        sostituzioni: [
          connessioneProvider.overrideWith(_ConnessioneNonRaggiungibile.new),
        ],
      );

      await tester.tap(pulsante('scala-ingrandisci'));
      await tester.pump();

      expect(scalaDi(c), 115);
    });
  });

  group('la scala arriva al testo (DFE-47)', () {
    testWidgets('al 150 % ingrandisce anche la barra e la copertura', (
      tester,
    ) async {
      await apriApp(
        tester,
        server(),
        sostituzioni: [
          connessioneProvider.overrideWith(_ConnessioneNonRaggiungibile.new),
        ],
      );
      await a150(tester);

      for (final testo in ['Testo 150 %', 'Riprova ora']) {
        final contesto = tester.element(find.text(testo));
        expect(
          MediaQuery.textScalerOf(contesto),
          const TextScaler.linear(1.5),
          reason: testo,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('cambiare la scala non perde il testo scritto, il focus né lo '
        'stato dei campi', (tester) async {
      await apriApp(tester, server());
      await tester.tap(campoNomeUtente());
      await tester.pump();
      await scrivi(tester, campoNomeUtente(), 'mario.rossi');
      final stato = tester.state(
        find.descendant(
          of: campoNomeUtente(),
          matching: find.byType(EditableText),
        ),
      );

      await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd);

      expect(haIlFocus(tester, campoNomeUtente()), isTrue);
      expect(testiVisibili(tester), contains('mario.rossi'));
      expect(
        tester.state(
          find.descendant(
            of: campoNomeUtente(),
            matching: find.byType(EditableText),
          ),
        ),
        same(stato),
        reason: 'l\'albero non si ricrea: nessun campo perde il suo stato',
      );

      await tester.tap(pulsante('scala-ingrandisci'));
      await tester.pump();
      expect(testiVisibili(tester), contains('mario.rossi'));
    });
  });
}
