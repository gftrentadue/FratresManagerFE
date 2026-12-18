import 'dart:convert';

import 'package:material_ui/material_ui.dart' show Scaffold, SelectableText;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/avvio.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/errore_configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';

import 'ambiente_finto.dart';
import 'core/api/server_finto.dart';

void main() {
  const id = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';

  // Il Server finto risponde a `/stato` (P6): niente rete vera nei test.
  List<Override> serverFinto() => [
    adattatoreApiProvider.overrideWithValue(
      ServerFinto([
        Risponde.json({'versione': '0.0.0', 'database': 'ok'}),
      ]),
    ),
  ];

  // dio mette le richieste in coda su timer da zero secondi, che solo
  // `pump(Duration.zero)` (non `pump()`) fa scattare.
  Future<void> lascia(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(Duration.zero);
    }
  }

  String configurazione(String indirizzo) =>
      jsonEncode({'indirizzo_api': indirizzo});

  testWidgets('con i file giusti l\'app si avvia e i provider sono pronti', (
    tester,
  ) async {
    final ambiente = AmbienteFinto(
      file: {
        nomeFileConfigurazione: configurazione('https://server.prova/api/v1'),
        nomeFilePostazione: jsonEncode({'id_dispositivo': id}),
      },
    );

    avvia(() => ambiente, sostituzioni: serverFinto());
    await lascia(tester);

    expect(find.text('Fratres Manager'), findsOneWidget);
    // Senza sessione l'app apre il login (P7).
    expect(find.text('Accesso'), findsOneWidget);
    // Il Server finto ha risposto a `/stato`: barra «Collegato», niente copertura.
    expect(find.text('Collegato'), findsOneWidget);
    expect(find.text('Riprova ora'), findsNothing);
    final contenitore = ProviderScope.containerOf(
      tester.element(find.text('Fratres Manager')),
    );
    expect(
      contenitore.read(configurazioneProvider).indirizzoApi.toString(),
      'https://server.prova/api/v1',
    );
    expect(contenitore.read(postazioneProvider).idDispositivo, id);
    expect(contenitore.read(tokenSessioneProvider), isNull);
  });

  testWidgets('al primo avvio crea i dati della postazione nell\'ambiente '
      'dato, non su disco', (tester) async {
    final ambiente = AmbienteFinto(
      file: {
        nomeFileConfigurazione: configurazione('https://server.prova/api/v1'),
      },
    );

    avvia(() => ambiente, sostituzioni: serverFinto());
    await lascia(tester);

    expect(ambiente.file, contains(nomeFilePostazione));
  });

  testWidgets('un scala_testo rimasto in postazione.json si ignora: il testo '
      'parte a 100 % (DFE-45)', (tester) async {
    final ambiente = AmbienteFinto(
      file: {
        nomeFileConfigurazione: configurazione('https://server.prova/api/v1'),
        nomeFilePostazione: jsonEncode({
          'id_dispositivo': id,
          'nome_computer': 'PC-PROVA',
          'scala_testo': 150,
        }),
      },
    );

    avvia(() => ambiente, sostituzioni: serverFinto());
    await lascia(tester);

    expect(find.text('Testo 100 %'), findsOneWidget);
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('Accesso'))),
      const TextScaler.linear(1),
    );
  });

  testWidgets('un file di configurazione sbagliato si vede a schermo', (
    tester,
  ) async {
    final ambiente = AmbienteFinto(
      file: {
        nomeFileConfigurazione: configurazione('http://server.prova/api/v1'),
      },
    );

    avvia(() => ambiente);
    await tester.pump();

    expect(find.text('Non si può avviare Fratres Manager'), findsOneWidget);
    expect(find.textContaining('http://server.prova/api/v1'), findsOneWidget);
    expect(find.text('Fratres Manager'), findsNothing);
  });

  testWidgets('un ambiente che non si apre si vede a schermo', (tester) async {
    avvia(() => throw const ErroreConfigurazione('Manca LOCALAPPDATA.'));
    await tester.pump();

    expect(find.text('Manca LOCALAPPDATA.'), findsOneWidget);
  });

  testWidgets('la schermata dell\'errore sta a 150 % senza overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(
      SchermataErroreConfigurazione(messaggio: 'Prova. ' * 80),
    );

    final scala = MediaQuery.textScalerOf(
      tester.element(find.byType(SelectableText)),
    );
    expect(scala.scale(10), 15, reason: 'la scala 150 % deve essere applicata');
    expect(tester.takeException(), isNull);
    expect(find.byType(Scaffold), findsOneWidget);
  });
}
