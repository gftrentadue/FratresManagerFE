import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';

const dispositivoDiProva = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';
const passwordDiProva = 'Password-di-prova1';

/// Apre l'app vera (router, guscio del collegamento, schermate) con un
/// Server finto, alla dimensione di una finestra del gestionale.
Future<ProviderContainer> apriApp(
  WidgetTester tester,
  ServerPerPercorso server, {
  Size dimensione = const Size(1280, 720),
  List<Override> sostituzioni = const [],
}) async {
  tester.view.physicalSize = dimensione;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: nessunRitento,
      overrides: [
        configurazioneProvider.overrideWithValue(
          Configurazione(
            indirizzoApi: Uri.parse('http://127.0.0.1:8000/api/v1'),
          ),
        ),
        postazioneProvider.overrideWithValue(
          const Postazione(
            idDispositivo: dispositivoDiProva,
            nomeComputer: 'PC-PROVA',
          ),
        ),
        adattatoreApiProvider.overrideWithValue(server),
        ...sostituzioni,
      ],
      child: const App(),
    ),
  );
  await lascia(tester);
  return ProviderScope.containerOf(tester.element(find.byType(App)));
}

/// dio mette le richieste in coda su timer da zero secondi: solo `pump` con
/// una durata li fa scattare. Un secondo di tempo finto: basta a finire il cambio
/// di pagina (300 ms) e a far partire le richieste in coda.
Future<void> lascia(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Fa passare [durata] di tempo finto, a pezzi, perché le richieste in coda
/// possano partire.
Future<void> avanza(WidgetTester tester, Duration durata) async {
  var fatto = Duration.zero;
  while (fatto < durata) {
    await tester.pump(const Duration(milliseconds: 500));
    fatto += const Duration(milliseconds: 500);
  }
  await lascia(tester);
}

Finder campoNomeUtente() => find.widgetWithText(TextFormField, 'Nome utente');
Finder campoPassword() => find.widgetWithText(TextFormField, 'Password');
Finder pulsanteAccedi() => find.widgetWithText(FilledButton, 'Accedi');

Future<void> scrivi(WidgetTester tester, Finder campo, String testo) async {
  await tester.enterText(campo, testo);
  await tester.pump();
}

/// Compila il modulo di login e preme «Accedi».
Future<void> accediDalModulo(
  WidgetTester tester, {
  String nome = 'mario.rossi',
  String password = passwordDiProva,
}) async {
  await scrivi(tester, campoNomeUtente(), nome);
  await scrivi(tester, campoPassword(), password);
  await tester.tap(pulsanteAccedi());
  await lascia(tester);
}

/// Tutto il testo che l'albero dei widget mostra o tiene nei campi.
List<String> testiVisibili(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    t.data ?? t.textSpan?.toPlainText() ?? '',
  for (final t in tester.widgetList<SelectableText>(
    find.byType(SelectableText),
  ))
    t.data ?? t.textSpan?.toPlainText() ?? '',
  for (final e in tester.widgetList<EditableText>(find.byType(EditableText)))
    e.controller.text,
];

/// Il campo di testo con il focus, per etichetta.
bool haIlFocus(WidgetTester tester, Finder campo) {
  final editable = find.descendant(
    of: campo,
    matching: find.byType(EditableText),
  );
  return tester.widget<EditableText>(editable).focusNode.hasFocus;
}

Future<void> tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
}

/// La pagina protetta si riconosce dal pulsante «Esci» (nel menu o nella
/// pagina di chi non ha funzioni).
Finder paginaProtetta() => find.widgetWithText(OutlinedButton, 'Esci');

/// Pochi passi brevi, 200 ms in tutto: bastano ad aprire una domanda e non a
/// far scattare le attese della ricerca e del salvataggio della scala.
Future<void> passiBrevi(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Risponde alla domanda di uscita (DFE-93) con il pulsante [etichetta]:
/// «Esci», «Chiudi», «Chiudi comunque» o «Resta».
Future<void> confermaDomanda(WidgetTester tester, String etichetta) async {
  await passiBrevi(tester);
  final pulsante = etichetta == 'Resta' ? TextButton : FilledButton;
  await tester.tap(find.widgetWithText(pulsante, etichetta));
  await tester.pump();
}

/// «Esci» e la conferma.
Future<void> esciConfermando(WidgetTester tester) async {
  await tester.ensureVisible(paginaProtetta());
  await tester.pump();
  await tester.tap(paginaProtetta());
  await confermaDomanda(tester, 'Esci');
}

/// Preme Ctrl + [tasto], [volte] volte, come farebbe l'operatore (DFE-48).
Future<void> premiScorciatoia(
  WidgetTester tester,
  LogicalKeyboardKey tasto, {
  int volte = 1,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  for (var i = 0; i < volte; i++) {
    await tester.sendKeyDownEvent(tasto);
    await tester.sendKeyUpEvent(tasto);
  }
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// Porta la scala a 150 % con Ctrl + (100 → 115 → 130 → 150): il percorso
/// vero, non un valore messo nel test (DFE-53).
Future<void> a150(WidgetTester tester) =>
    premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd, volte: 3);
