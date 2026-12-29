import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/connessione/barra_connessione.dart';
import 'package:fratres_manager/core/connessione/copertura_connessione.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';
import 'package:material_ui/material_ui.dart';

/// Servizio sostituito: lo stato lo decide la prova, niente rete né timer.
class ConnessioneFinta extends ServizioConnessione {
  ConnessioneFinta(this.iniziale);

  final StatoConnessione iniziale;
  int riprove = 0;

  @override
  StatoConnessione build() => iniziale;

  @override
  Future<void> riprovaOra() async => riprove++;

  void imposta(StatoConnessione nuovo) => state = nuovo;
}

const _nonRaggiungibile = NonCollegato(
  motivo: MotivoNonCollegato.serverNonRaggiungibile,
  messaggio: 'Non riesco a raggiungere il Server.',
);

/// Una pagina con un modulo: un campo di testo e un pulsante che conta i clic.
class _PaginaModulo extends StatefulWidget {
  const _PaginaModulo({required this.clic});

  final ValueNotifier<int> clic;

  @override
  State<_PaginaModulo> createState() => _StatoPaginaModulo();
}

class _StatoPaginaModulo extends State<_PaginaModulo> {
  final controller = TextEditingController();
  final focus = FocusNode();

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextField(
          key: const ValueKey('campo'),
          controller: controller,
          focusNode: focus,
        ),
        ElevatedButton(
          onPressed: () => widget.clic.value++,
          child: const Text('Salva'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Seconda pagina')),
            ),
          ),
          child: const Text('Vai'),
        ),
      ],
    ),
  );
}

void main() {
  late ConnessioneFinta servizio;
  final clic = ValueNotifier<int>(0);

  Future<void> apri(
    WidgetTester tester,
    StatoConnessione iniziale, {
    String indirizzo = 'http://127.0.0.1:8000/api/v1',
    double scala = 1,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scala;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    clic.value = 0;
    servizio = ConnessioneFinta(iniziale);

    await tester.pumpWidget(
      ProviderScope(
        retry: nessunRitento,
        overrides: [
          configurazioneProvider.overrideWithValue(
            Configurazione(indirizzoApi: Uri.parse(indirizzo)),
          ),
          connessioneProvider.overrideWith(() => servizio),
        ],
        child: MaterialApp(
          builder: (context, child) => GuscioConnessione(child: child!),
          home: _PaginaModulo(clic: clic),
        ),
      ),
    );
  }

  Finder coperta() => find.text('Riprova ora');

  group('barra', () {
    testWidgets('«Collegato» con il pallino verde', (tester) async {
      await apri(tester, const Collegato());

      expect(find.byType(BarraConnessione), findsOneWidget);
      expect(find.text('Collegato'), findsOneWidget);
      expect(find.text('Non collegato'), findsNothing);
      expect(find.textContaining('Oggi: '), findsOneWidget);
    });

    testWidgets('«Non collegato» e «verifica» hanno ognuno il suo testo', (
      tester,
    ) async {
      await apri(tester, _nonRaggiungibile);
      expect(find.text('Non collegato'), findsOneWidget);

      servizio.imposta(const InVerifica());
      await tester.pump();
      expect(find.text('Verifica del collegamento…'), findsOneWidget);
    });

    testWidgets('il colore cambia con lo stato, il testo c\'è sempre', (
      tester,
    ) async {
      Color? colore() {
        final pallino = tester.widget<Container>(
          find.byKey(const ValueKey('pallino-connessione')),
        );
        return (pallino.decoration! as BoxDecoration).color;
      }

      await apri(tester, const Collegato());
      final collegato = colore();
      servizio.imposta(_nonRaggiungibile);
      await tester.pump();

      expect(colore(), isNot(collegato));
    });

    testWidgets('c\'è anche su un\'altra pagina e con la copertura', (
      tester,
    ) async {
      await apri(tester, const Collegato());
      await tester.tap(find.text('Vai'));
      await tester.pumpAndSettle();

      expect(find.text('Seconda pagina'), findsOneWidget);
      expect(find.text('Collegato'), findsOneWidget);

      servizio.imposta(_nonRaggiungibile);
      await tester.pump();
      expect(find.text('Non collegato'), findsOneWidget);
    });
  });

  group('copertura', () {
    testWidgets('collegato: nessuna copertura', (tester) async {
      await apri(tester, const Collegato());

      expect(coperta(), findsNothing);
      expect(find.text('Salva'), findsOneWidget);
    });

    testWidgets('in verifica: copertura già attiva, senza «Riprova ora» '
        'cliccabile', (tester) async {
      await apri(tester, const InVerifica());

      expect(find.text('Mi collego al Server…'), findsOneWidget);
      final pulsante = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Riprova ora'),
      );
      expect(pulsante.onPressed, isNull);
    });

    testWidgets('mostra motivo, messaggio e indirizzo del Server', (
      tester,
    ) async {
      await apri(
        tester,
        const NonCollegato(
          motivo: MotivoNonCollegato.databaseNonRaggiungibile,
          messaggio: 'Il Server risponde, ma il suo database no.',
        ),
        indirizzo: 'https://server.prova/api/v1',
      );

      expect(
        find.text('Server raggiungibile, database non raggiungibile'),
        findsOneWidget,
      );
      expect(
        find.text('Il Server risponde, ma il suo database no.'),
        findsOneWidget,
      );
      expect(find.text('https://server.prova/api/v1'), findsOneWidget);
      expect(find.byType(SelectableText), findsOneWidget);
    });

    testWidgets('«Riprova ora» chiede un controllo subito', (tester) async {
      await apri(tester, _nonRaggiungibile);

      await tester.tap(coperta());
      await tester.pump();

      expect(servizio.riprove, 1);
    });

    testWidgets('mentre controlla il pulsante è fermo', (tester) async {
      await apri(tester, _nonRaggiungibile.conVerificaInCorso(true));

      final pulsante = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Riprova ora'),
      );
      expect(pulsante.onPressed, isNull);
    });

    testWidgets('assorbe i clic: un pulsante sotto non scatta', (tester) async {
      await apri(tester, _nonRaggiungibile);

      await tester.tap(find.text('Salva'), warnIfMissed: false);
      await tester.pump();

      expect(clic.value, 0);
    });

    testWidgets('assorbe la tastiera: il campo sotto non riceve niente', (
      tester,
    ) async {
      await apri(tester, const Collegato());
      await tester.tap(find.byKey(const ValueKey('campo')));
      await tester.pump();
      servizio.imposta(_nonRaggiungibile);
      await tester.pump();

      // Anche una richiesta di focus fatta dalla pagina sotto non passa.
      tester
          .state<_StatoPaginaModulo>(find.byType(_PaginaModulo))
          .focus
          .requestFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      final stato = tester.state<_StatoPaginaModulo>(
        find.byType(_PaginaModulo),
      );
      expect(stato.controller.text, isEmpty);
      final focus = FocusManager.instance.primaryFocus;
      expect(focus, isNotNull);
      final ancestoreCopertura = find.ancestor(
        of: find.text('Riprova ora'),
        matching: find.byType(FocusScope),
      );
      expect(
        tester
            .elementList(ancestoreCopertura)
            .any(
              (e) =>
                  focus!.context != null &&
                  focus.ancestors.any((a) => a.context == e),
            ),
        isTrue,
        reason: 'il focus deve stare dentro la copertura',
      );
    });

    testWidgets('un modulo aperto non si perde: stesso stato, stesso testo, '
        'focus di nuovo sul campo', (tester) async {
      await apri(tester, const Collegato());
      await tester.enterText(find.byKey(const ValueKey('campo')), 'Rossi');
      await tester.tap(find.byKey(const ValueKey('campo')));
      await tester.pump();
      final prima = tester.state<_StatoPaginaModulo>(
        find.byType(_PaginaModulo),
      );
      final campoFocus = FocusManager.instance.primaryFocus;

      servizio.imposta(_nonRaggiungibile);
      await tester.pump();
      expect(coperta(), findsOneWidget);

      servizio.imposta(const Collegato());
      await tester.pump();
      await tester.pump();

      expect(coperta(), findsNothing);
      final dopo = tester.state<_StatoPaginaModulo>(find.byType(_PaginaModulo));
      expect(identical(prima, dopo), isTrue);
      expect(dopo.controller.text, 'Rossi');
      expect(FocusManager.instance.primaryFocus, same(campoFocus));
    });

    testWidgets('anche una pagina aperta sopra la prima resta com\'è', (
      tester,
    ) async {
      await apri(tester, const Collegato());
      await tester.tap(find.text('Vai'));
      await tester.pumpAndSettle();

      servizio.imposta(_nonRaggiungibile);
      await tester.pump();
      servizio.imposta(const Collegato());
      await tester.pump();

      expect(find.text('Seconda pagina'), findsOneWidget);
    });

    testWidgets('a 150 % con un testo lungo non ha overflow', (tester) async {
      await apri(
        tester,
        NonCollegato(
          motivo: MotivoNonCollegato.rispostaInattesa,
          messaggio: 'Il Server ha risposto in modo inatteso. ' * 12,
        ),
        indirizzo:
            'https://server-con-un-nome-molto-molto-lungo.rete-interna'
            '.associazione-fratres.example/api/v1',
        scala: 1.5,
      );

      final scala = MediaQuery.textScalerOf(
        tester.element(find.byType(FilledButton)),
      );
      expect(scala.scale(10), 15);
      expect(tester.takeException(), isNull);
      expect(coperta(), findsOneWidget);
    });

    testWidgets('a 150 % e con la finestra bassa si scorre, senza overflow', (
      tester,
    ) async {
      await apri(tester, _nonRaggiungibile, scala: 1.5);
      tester.view.physicalSize = const Size(640, 360);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}
