import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../../sessione_prova.dart';
import '../api/server_finto.dart';

void main() {
  const login = 'POST /accesso';

  group('voci di menu per ruolo (DFE-50)', () {
    test('LIVELLO_1: Utenze e Registro', () {
      expect(vociMenu(Ruolo.livello1).map((v) => v.etichetta), [
        'Utenze',
        'Registro',
      ]);
    });

    test('AMMINISTRATORE_SISTEMA: anche Dispositivi', () {
      expect(vociMenu(Ruolo.amministratoreSistema).map((v) => v.etichetta), [
        'Utenze',
        'Registro',
        'Dispositivi',
      ]);
    });

    test('LIVELLO_2 e LIVELLO_3 non hanno voci in questa versione', () {
      expect(vociMenu(Ruolo.livello2), isEmpty);
      expect(vociMenu(Ruolo.livello3), isEmpty);
    });

    test(
      'il percorso iniziale è la prima voce, o la pagina senza funzioni',
      () {
        expect(percorsoIniziale(Ruolo.livello1), percorsoUtenze);
        expect(percorsoIniziale(Ruolo.amministratoreSistema), percorsoUtenze);
        expect(percorsoIniziale(Ruolo.livello2), percorsoNessunaFunzione);
        expect(percorsoIniziale(Ruolo.livello3), percorsoNessunaFunzione);
      },
    );

    test('un ruolo apre solo le pagine delle sue voci', () {
      expect(percorsoPermesso(Ruolo.livello1, percorsoRegistro), isTrue);
      expect(percorsoPermesso(Ruolo.livello1, percorsoDispositivi), isFalse);
      expect(
        percorsoPermesso(Ruolo.livello1, percorsoNessunaFunzione),
        isFalse,
      );
      expect(
        percorsoPermesso(Ruolo.amministratoreSistema, percorsoDispositivi),
        isTrue,
      );
      expect(percorsoPermesso(Ruolo.livello2, percorsoNessunaFunzione), isTrue);
      expect(percorsoPermesso(Ruolo.livello2, percorsoUtenze), isFalse);
    });
  });

  Future<ProviderContainer> entraComeRuolo(
    WidgetTester tester,
    String ruolo, {
    int scala = 100,
    String nome = 'Mario',
    String cognome = 'Rossi',
  }) async {
    final c = await apriApp(
      tester,
      ServerPerPercorso({
        login: [
          Risponde.json(
            rispostaAccesso(
              ruolo: ruolo,
              scalaTesto: scala,
              nome: nome,
              cognome: cognome,
            ),
          ),
        ],
      }),
    );
    await accediDalModulo(tester);
    return c;
  }

  String percorsoCorrente(ProviderContainer c) =>
      c.read(routerProvider).routeInformationProvider.value.uri.path;

  Finder voce(String etichetta) => find.descendant(
    of: find.byType(NavigationRail),
    matching: find.text(etichetta),
  );

  group('guscio per ruolo (DFE-51)', () {
    testWidgets('LIVELLO_1 vede Utenze e Registro, non Dispositivi', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_1');

      expect(percorsoCorrente(c), percorsoUtenze);
      expect(voce('Utenze'), findsOneWidget);
      expect(voce('Registro'), findsOneWidget);
      expect(voce('Dispositivi'), findsNothing);
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.text('Livello 1'), findsOneWidget);
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets('AMMINISTRATORE_SISTEMA vede le tre voci', (tester) async {
      await entraComeRuolo(tester, 'AMMINISTRATORE_SISTEMA');

      expect(voce('Utenze'), findsOneWidget);
      expect(voce('Registro'), findsOneWidget);
      expect(voce('Dispositivi'), findsOneWidget);
      expect(find.text('Amministratore di sistema'), findsOneWidget);
    });

    for (final ruolo in ['LIVELLO_2', 'LIVELLO_3']) {
      testWidgets('$ruolo: nessun menu, la pagina lo dice e c\'è «Esci»', (
        tester,
      ) async {
        final c = await entraComeRuolo(tester, ruolo);

        expect(percorsoCorrente(c), percorsoNessunaFunzione);
        expect(find.byType(NavigationRail), findsNothing);
        expect(
          find.text('Nessuna funzione disponibile in questa versione'),
          findsOneWidget,
        );
        expect(find.text('Mario Rossi'), findsOneWidget);
        expect(paginaProtetta(), findsOneWidget);
      });
    }

    testWidgets('toccare una voce cambia pagina e la seleziona', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'AMMINISTRATORE_SISTEMA');

      await tester.tap(voce('Registro'));
      await lascia(tester);
      expect(percorsoCorrente(c), percorsoRegistro);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        1,
      );
      expect(find.text('Questa funzione è in preparazione.'), findsOneWidget);

      await tester.tap(voce('Dispositivi'));
      await lascia(tester);
      expect(percorsoCorrente(c), percorsoDispositivi);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        2,
      );
    });

    testWidgets('una pagina non permessa riporta alla prima voce', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_1');

      c.read(routerProvider).go(percorsoDispositivi);
      await lascia(tester);

      expect(percorsoCorrente(c), percorsoUtenze);
    });

    testWidgets('LIVELLO_2 che apre un percorso non suo torna alla pagina '
        'senza funzioni', (tester) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_2');

      c.read(routerProvider).go(percorsoUtenze);
      await lascia(tester);

      expect(percorsoCorrente(c), percorsoNessunaFunzione);
    });

    testWidgets('«Esci» riporta al login e toglie il menu', (tester) async {
      final c = await apriApp(
        tester,
        ServerPerPercorso({
          login: [Risponde.json(rispostaAccesso())],
          'POST /accesso/uscita': [const Risponde(204, '')],
        }),
      );
      await accediDalModulo(tester);

      await tester.tap(paginaProtetta());
      await lascia(tester);

      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Accesso'), findsOneWidget);
      expect(percorsoCorrente(c), percorsoAccesso);
    });
  });

  group('a 150 % (RNF-13) la finestra da 1280×720 non va in overflow', () {
    const cognomeLungo = 'Della Rovere Montefeltro-Castelbarco';

    for (final ruolo in [
      'LIVELLO_1',
      'LIVELLO_2',
      'LIVELLO_3',
      'AMMINISTRATORE_SISTEMA',
    ]) {
      testWidgets('$ruolo, con un nome lungo', (tester) async {
        await entraComeRuolo(
          tester,
          ruolo,
          scala: 150,
          nome: 'Maria Alessandra',
          cognome: cognomeLungo,
        );

        expect(
          MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first)),
          const TextScaler.linear(1.5),
        );
        expect(tester.takeException(), isNull);
        expect(paginaProtetta(), findsOneWidget);
        // «Esci» resta nella finestra, anche con il blocco utente alto.
        final area = tester.getRect(paginaProtetta());
        expect(area.bottom, lessThanOrEqualTo(720));
        expect(area.right, lessThanOrEqualTo(1280));
      });
    }

    // La pagina Utenze (P9) ha le sue prove a 150 % in `pagina_utenze_test`.
    for (final percorso in [percorsoRegistro, percorsoDispositivi]) {
      testWidgets('la pagina segnaposto $percorso', (tester) async {
        final c = await entraComeRuolo(
          tester,
          'AMMINISTRATORE_SISTEMA',
          scala: 150,
        );

        c.read(routerProvider).go(percorso);
        await lascia(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Questa funzione è in preparazione.'), findsOneWidget);
      });
    }

    testWidgets('con l\'avviso della scala non salvata nella barra', (
      tester,
    ) async {
      final c = await apriApp(
        tester,
        ServerPerPercorso({
          login: [
            Risponde.json(
              rispostaAccesso(ruolo: 'AMMINISTRATORE_SISTEMA', scalaTesto: 150),
            ),
          ],
          'PUT /accesso/scala-testo': [
            Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
          ],
        }),
      );
      await accediDalModulo(tester);

      await premiScorciatoia(tester, LogicalKeyboardKey.minus, volte: 1);
      await avanza(tester, const Duration(seconds: 3));

      expect(
        find.byKey(const ValueKey('avviso-scala-non-salvata')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      expect(c.read(sessioneProvider), isNotNull);
    });
  });
}
