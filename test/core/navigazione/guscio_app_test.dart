import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/navigazione/blocco_utente.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../../sessione_prova.dart';
import '../api/server_finto.dart';

void main() {
  const login = 'POST /accesso';

  group('voci di menu per ruolo (DFE-50, DFE-78)', () {
    test('LIVELLO_1: Donatori, Utenze e Registro', () {
      expect(vociMenu(Ruolo.livello1).map((v) => v.etichetta), [
        'Donatori',
        'Utenze',
        'Registro',
      ]);
    });

    test('AMMINISTRATORE_SISTEMA: anche Dispositivi', () {
      expect(vociMenu(Ruolo.amministratoreSistema).map((v) => v.etichetta), [
        'Donatori',
        'Utenze',
        'Registro',
        'Dispositivi',
      ]);
    });

    test('LIVELLO_2 ha solo Donatori, LIVELLO_3 niente', () {
      expect(vociMenu(Ruolo.livello2).map((v) => v.etichetta), ['Donatori']);
      expect(vociMenu(Ruolo.livello3), isEmpty);
    });

    test(
      'il percorso iniziale è la prima voce, o la pagina senza funzioni',
      () {
        expect(percorsoIniziale(Ruolo.livello1), percorsoDonatori);
        expect(percorsoIniziale(Ruolo.livello2), percorsoDonatori);
        expect(percorsoIniziale(Ruolo.amministratoreSistema), percorsoDonatori);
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
      expect(percorsoPermesso(Ruolo.livello2, percorsoUtenze), isFalse);
      expect(percorsoPermesso(Ruolo.livello3, percorsoNessunaFunzione), isTrue);
    });

    test('la scheda e «Nuovo donatore» sono di L1, L2 e AMM, non di L3', () {
      for (final percorso in [
        percorsoNuovoDonatore,
        percorsoScheda('abc-123'),
      ]) {
        for (final ruolo in [
          Ruolo.livello1,
          Ruolo.livello2,
          Ruolo.amministratoreSistema,
        ]) {
          expect(percorsoPermesso(ruolo, percorso), isTrue, reason: percorso);
        }
        expect(percorsoPermesso(Ruolo.livello3, percorso), isFalse);
      }
    });

    test('un identificativo non aggiunge livelli al percorso', () {
      expect(percorsoScheda('a/b'), '/donatori/a%2Fb');
    });
  });

  Future<ProviderContainer> entraComeRuolo(
    WidgetTester tester,
    String ruolo, {
    int scala = 100,
    String nome = 'Mario',
    String cognome = 'Rossi',
  }) async {
    // La pagina della scheda la legge; qui non interessa che cosa risponde.
    final scheda = Risponde.errore(404, 'DONATORE_NON_TROVATO');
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
        'GET /donatori/abc-123': [scheda],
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

  /// La voce di chi ne ha una sola.
  Finder voceUnica() => find.widgetWithText(ListTile, 'Donatori');

  group('guscio per ruolo (DFE-51)', () {
    testWidgets('LIVELLO_1 parte da Donatori e non vede Dispositivi', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_1');

      expect(percorsoCorrente(c), percorsoDonatori);
      expect(voce('Donatori'), findsOneWidget);
      expect(voce('Utenze'), findsOneWidget);
      expect(voce('Registro'), findsOneWidget);
      expect(voce('Dispositivi'), findsNothing);
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.text('Livello 1'), findsOneWidget);
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets('AMMINISTRATORE_SISTEMA vede le quattro voci', (tester) async {
      await entraComeRuolo(tester, 'AMMINISTRATORE_SISTEMA');

      expect(voce('Donatori'), findsOneWidget);
      expect(voce('Utenze'), findsOneWidget);
      expect(voce('Registro'), findsOneWidget);
      expect(voce('Dispositivi'), findsOneWidget);
      expect(find.text('Amministratore di sistema'), findsOneWidget);
    });

    testWidgets('LIVELLO_2: una voce sola, senza NavigationRail, con nome ed '
        '«Esci»', (tester) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_2');

      expect(percorsoCorrente(c), percorsoDonatori);
      expect(find.byType(NavigationRail), findsNothing);
      expect(voceUnica(), findsOneWidget);
      expect(tester.widget<ListTile>(find.byType(ListTile)).selected, isTrue);
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(find.text('Livello 2'), findsOneWidget);
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets('LIVELLO_3: nessun menu, la pagina lo dice e c\'è «Esci»', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_3');

      expect(percorsoCorrente(c), percorsoNessunaFunzione);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(ListTile), findsNothing);
      expect(
        find.text('Nessuna funzione disponibile in questa versione'),
        findsOneWidget,
      );
      expect(find.text('Mario Rossi'), findsOneWidget);
      expect(paginaProtetta(), findsOneWidget);
    });

    testWidgets('dalla scheda la voce resta evidenziata e riporta a '
        '«Donatori»', (tester) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_2');

      c.read(routerProvider).go(percorsoScheda('abc-123'));
      await lascia(tester);
      expect(find.text('Scheda del donatore'), findsOneWidget);
      expect(tester.widget<ListTile>(find.byType(ListTile)).selected, isTrue);

      await tester.tap(voceUnica());
      await lascia(tester);
      expect(percorsoCorrente(c), percorsoDonatori);
      expect(find.text('Scheda del donatore'), findsNothing);
    });

    testWidgets('«nuovo» non è l\'identificativo di una scheda', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_1');

      c.read(routerProvider).go(percorsoNuovoDonatore);
      await lascia(tester);

      expect(find.text('Nuovo donatore'), findsOneWidget);
      expect(find.text('Scheda del donatore'), findsNothing);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        0,
      );
    });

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
        2,
      );
      expect(find.text('Nessuna voce da mostrare.'), findsOneWidget);

      await tester.tap(voce('Dispositivi'));
      await lascia(tester);
      expect(percorsoCorrente(c), percorsoDispositivi);
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        3,
      );
    });

    testWidgets('una pagina non permessa riporta alla prima voce', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_1');

      c.read(routerProvider).go(percorsoDispositivi);
      await lascia(tester);

      expect(percorsoCorrente(c), percorsoDonatori);
    });

    testWidgets('LIVELLO_2 che apre un percorso non suo torna a «Donatori»', (
      tester,
    ) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_2');

      c.read(routerProvider).go(percorsoUtenze);
      await lascia(tester);

      expect(percorsoCorrente(c), percorsoDonatori);
    });

    testWidgets('LIVELLO_3 non apre una scheda', (tester) async {
      final c = await entraComeRuolo(tester, 'LIVELLO_3');

      c.read(routerProvider).go(percorsoScheda('abc-123'));
      await lascia(tester);

      expect(percorsoCorrente(c), percorsoNessunaFunzione);
      expect(find.text('Scheda del donatore'), findsNothing);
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
        // Il menu scorre: senza overflow l'ultima voce potrebbe comunque
        // restare fuori vista, sotto il blocco utente.
        if (ruolo == 'AMMINISTRATORE_SISTEMA') {
          expect(
            tester.getRect(voce('Dispositivi')).bottom,
            lessThanOrEqualTo(tester.getRect(find.byType(BloccoUtente)).top),
          );
        }
      });
    }

    for (final ruolo in ['LIVELLO_2', 'AMMINISTRATORE_SISTEMA']) {
      testWidgets('$ruolo, sulla scheda di un donatore', (tester) async {
        final c = await entraComeRuolo(tester, ruolo, scala: 150);

        c.read(routerProvider).go(percorsoScheda('abc-123'));
        await lascia(tester);

        expect(tester.takeException(), isNull);
      });
    }

    // Utenze (P9), Dispositivi (P10) e Registro (P10-bis) hanno le loro prove
    // a 150 %.
    // La barra al completo: collegamento, data di oggi, avviso e selettore.
    for (final (partenza, tasto) in [
      (150, LogicalKeyboardKey.minus),
      (125, LogicalKeyboardKey.equal),
    ]) {
      testWidgets('con l\'avviso della scala non salvata nella barra, '
          'partendo da $partenza %', (tester) async {
        final c = await apriApp(
          tester,
          ServerPerPercorso({
            login: [
              Risponde.json(
                rispostaAccesso(
                  ruolo: 'AMMINISTRATORE_SISTEMA',
                  scalaTesto: partenza,
                ),
              ),
            ],
            'PUT /accesso/scala-testo': [
              Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
            ],
          }),
        );
        await accediDalModulo(tester);

        await premiScorciatoia(tester, tasto, volte: 1);
        await avanza(tester, const Duration(seconds: 3));

        expect(
          find.byKey(const ValueKey('avviso-scala-non-salvata')),
          findsOneWidget,
        );
        expect(find.textContaining('Oggi: '), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(c.read(sessioneProvider), isNotNull);
      });
    }
  });
}
