import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/interfaccia/campo_data.dart';
import 'package:fratres_manager/core/interfaccia/testo_date.dart';
import 'package:material_ui/material_ui.dart';

import '../../sessione_prova.dart';

void main() {
  final modulo = GlobalKey<FormState>();
  late TextEditingController testo;

  setUp(() => testo = TextEditingController());

  /// Il campo in un modulo, con una sessione: senza, il calendario si chiude
  /// da solo.
  Future<ProviderContainer> apri(
    WidgetTester tester, {
    bool obbligatoria = false,
    bool abilitato = true,
    Giorno? primo,
    Giorno? ultimo,
    double scala = 1,
    List<String>? cambiati,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final contenitore = ProviderContainer(retry: nessunRitento);
    addTearDown(contenitore.dispose);
    contenitore.read(sessioneProvider.notifier).apri(sessioneProva());

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: contenitore,
        child: MaterialApp(
          locale: const Locale('it'),
          supportedLocales: const [Locale('it')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scala)),
            child: child!,
          ),
          home: Scaffold(
            body: Form(
              key: modulo,
              child: SizedBox(
                width: 320,
                child: CampoData(
                  controller: testo,
                  etichetta: 'Nato il',
                  obbligatoria: obbligatoria,
                  abilitato: abilitato,
                  primo: primo,
                  ultimo: ultimo,
                  onChanged: cambiati?.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return contenitore;
  }

  Future<void> apriCalendario(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Scegli dal calendario'));
    await tester.pumpAndSettle();
  }

  Future<bool> convalida(WidgetTester tester) async {
    final valido = modulo.currentState!.validate();
    await tester.pump();
    return valido;
  }

  testWidgets('vuoto va bene se la data non è obbligatoria', (tester) async {
    await apri(tester);

    expect(await convalida(tester), isTrue);
  });

  testWidgets('vuoto non va bene se è obbligatoria', (tester) async {
    await apri(tester, obbligatoria: true);

    expect(await convalida(tester), isFalse);
    expect(find.text(messaggioDataMancante), findsOneWidget);
  });

  testWidgets('un testo sbagliato blocca il modulo anche se la data è '
      'facoltativa', (tester) async {
    await apri(tester);

    await tester.enterText(find.byType(TextFormField), '30/02/1980');
    expect(await convalida(tester), isFalse);
    expect(find.text(messaggioDataInesistente), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '30/1');
    expect(await convalida(tester), isFalse);
    expect(find.text(messaggioDataScrittaMale), findsOneWidget);
  });

  testWidgets('il calendario parte dalla data scritta e scrive quella scelta', (
    tester,
  ) async {
    final cambiati = <String>[];
    await apri(tester, cambiati: cambiati);
    await tester.enterText(find.byType(TextFormField), '5/2/1980');
    cambiati.clear();

    await apriCalendario(tester);
    await tester.tap(find.text('14'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(testo.text, '14/02/1980');
    expect(cambiati, ['14/02/1980']);
  });

  testWidgets('«Annulla» nel calendario lascia il testo com\'era', (
    tester,
  ) async {
    await apri(tester);
    await tester.enterText(find.byType(TextFormField), 'abc');

    await apriCalendario(tester);
    await tester.tap(find.text('Annulla'));
    await tester.pumpAndSettle();

    expect(testo.text, 'abc');
  });

  testWidgets('una data scritta fuori dai limiti apre il calendario sul '
      'limite', (tester) async {
    await apri(
      tester,
      primo: Giorno.daApi('2020-03-10'),
      ultimo: Giorno.daApi('2020-03-20'),
    );
    await tester.enterText(find.byType(TextFormField), '01/01/1900');

    await apriCalendario(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(testo.text, '10/03/2020');
  });

  testWidgets('spento: non si apre il calendario', (tester) async {
    await apri(tester, abilitato: false);

    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNull,
    );
  });

  testWidgets('il calendario si chiude se la sessione finisce', (tester) async {
    final contenitore = await apri(tester);
    await apriCalendario(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);

    contenitore.read(sessioneProvider.notifier).chiudi();
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsNothing);
  });

  testWidgets('a 150 % campo, errore e calendario stanno senza overflow', (
    tester,
  ) async {
    await apri(tester, obbligatoria: true, scala: 1.5);

    expect(await convalida(tester), isFalse);
    await apriCalendario(tester);

    expect(tester.takeException(), isNull);
  });
}
