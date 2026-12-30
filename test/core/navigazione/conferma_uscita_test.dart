import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../../sessione_prova.dart';
import '../api/server_finto.dart';

const _login = 'POST /accesso';
const _primo = 'POST /accesso/primo';
const _uscita = 'POST /accesso/uscita';

const _chiudere = 'Chiudere Fratres Manager?';
const _uscire = 'Uscire dal gestionale?';

final _resta = find.widgetWithText(TextButton, 'Resta');

/// La «X»: la risposta arriva in [_Chiusura.risposta], `null` finché manca.
class _Chiusura {
  _Chiusura() {
    unawaited(
      WidgetsBinding.instance.handleRequestAppExit().then((r) => risposta = r),
    );
  }

  AppExitResponse? risposta;
}

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.tap(cosa);
  await lascia(tester);
}

Future<(ProviderContainer, ServerPerPercorso)> _apri(
  WidgetTester tester, {
  String ruolo = 'LIVELLO_1',
  bool entra = true,
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    _login: [Risponde.json(rispostaAccesso(ruolo: ruolo))],
    _uscita: [const Risponde(204, '')],
    ...altri,
  });
  final c = await apriApp(tester, server);
  if (entra) await accediDalModulo(tester);
  return (c, server);
}

void main() {
  group('«X» senza sessione (DFE-93)', () {
    testWidgets('al login chiede: «Resta» non chiude, «Chiudi» chiude senza '
        'chiamare il Server', (tester) async {
      final (_, server) = await _apri(tester, entra: false);
      await scrivi(tester, campoNomeUtente(), 'mario.rossi');

      final prima = _Chiusura();
      await lascia(tester);
      expect(find.text(_chiudere), findsOneWidget);
      await _tocca(tester, _resta);
      expect(prima.risposta, AppExitResponse.cancel);
      expect(find.text(_chiudere), findsNothing);

      final seconda = _Chiusura();
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);
      expect(seconda.risposta, AppExitResponse.exit);
      expect(server.richiesteA(_uscita), isEmpty);
    });

    testWidgets('anche alla scelta della prima password', (tester) async {
      await _apri(
        tester,
        entra: false,
        altri: {
          _login: [Risponde.errore(409, 'PRIMO_ACCESSO_RICHIESTO')],
        },
      );
      await accediDalModulo(tester, password: 'Ab3dEf9h');
      expect(find.text('Salva la password e accedi'), findsOneWidget);

      final chiusura = _Chiusura();
      await lascia(tester);
      expect(find.text(_chiudere), findsOneWidget);
      await _tocca(tester, _resta);

      expect(chiusura.risposta, AppExitResponse.cancel);
      expect(find.text('Salva la password e accedi'), findsOneWidget);
    });

    testWidgets('accesso riuscito con la domanda aperta: la domanda sparisce e '
        'una nuova «X» funziona', (tester) async {
      final attesa = Completer<Esito>();
      await _apri(
        tester,
        entra: false,
        altri: {
          _login: [Attende(attesa.future)],
        },
      );
      await accediDalModulo(tester);
      final prima = _Chiusura();
      await lascia(tester);
      expect(find.text(_chiudere), findsOneWidget);

      attesa.complete(Risponde.json(rispostaAccesso()));
      await lascia(tester);

      expect(tester.takeException(), isNull);
      expect(find.text(_chiudere), findsNothing);
      expect(prima.risposta, AppExitResponse.cancel);
      expect(paginaProtetta(), findsOneWidget);

      final seconda = _Chiusura();
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);
      expect(seconda.risposta, AppExitResponse.exit);
    });
  });

  group('«Esci» (DFE-93)', () {
    for (final ruolo in ['LIVELLO_1', 'LIVELLO_3']) {
      testWidgets('$ruolo: chiede; «Resta» tiene la sessione, «Esci» esce', (
        tester,
      ) async {
        final (c, server) = await _apri(tester, ruolo: ruolo);

        await _tocca(tester, paginaProtetta());
        expect(find.text(_uscire), findsOneWidget);
        await _tocca(tester, _resta);
        expect(c.read(sessioneProvider), isNotNull);
        expect(server.richiesteA(_uscita), isEmpty);

        await _tocca(tester, paginaProtetta());
        await _tocca(tester, find.widgetWithText(FilledButton, 'Esci'));
        expect(c.read(sessioneProvider), isNull);
        expect(server.richiesteA(_uscita), hasLength(1));
        expect(find.text(_uscire), findsNothing);
      });
    }
  });

  group('una domanda sola', () {
    testWidgets('due volte la «X»', (tester) async {
      await _apri(tester);

      final prima = _Chiusura();
      final seconda = _Chiusura();
      await lascia(tester);

      expect(find.text(_chiudere), findsOneWidget);
      expect(seconda.risposta, AppExitResponse.cancel);
      expect(prima.risposta, isNull);
      await _tocca(tester, _resta);
      expect(prima.risposta, AppExitResponse.cancel);
    });

    testWidgets('«Esci» e poi la «X»', (tester) async {
      await _apri(tester);
      await _tocca(tester, paginaProtetta());

      final chiusura = _Chiusura();
      await lascia(tester);

      expect(chiusura.risposta, AppExitResponse.cancel);
      expect(find.text(_uscire), findsOneWidget);
      expect(find.text(_chiudere), findsNothing);
    });

    testWidgets('«Esci» con una scrittura in corso e poi la «X»', (
      tester,
    ) async {
      final (c, _) = await _apri(tester);
      final attesa = Completer<void>();
      unawaited(c.read(scrittureInCorsoProvider).segui(() => attesa.future));
      await _tocca(tester, paginaProtetta());

      final chiusura = _Chiusura();
      await lascia(tester);

      expect(chiusura.risposta, AppExitResponse.cancel);
      expect(find.byType(AlertDialog), findsOneWidget);
      attesa.complete();
      await lascia(tester);
    });

    testWidgets('dopo «Chiudi», con l\'uscita lenta, una seconda «X» non '
        'chiede di nuovo', (tester) async {
      final mai = Completer<Esito>();
      final (_, server) = await _apri(
        tester,
        altri: {
          _uscita: [Attende(mai.future)],
        },
      );

      final prima = _Chiusura();
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);
      expect(prima.risposta, isNull);

      final seconda = _Chiusura();
      await lascia(tester);
      expect(find.byType(AlertDialog), findsNothing);
      await avanza(tester, const Duration(seconds: 4));

      expect(prima.risposta, AppExitResponse.exit);
      expect(seconda.risposta, AppExitResponse.exit);
      expect(server.richiesteA(_uscita), hasLength(1));
    });
  });

  group('sessione chiusa dal Server con la domanda aperta', () {
    Future<void> chiudeLaSessione(WidgetTester tester, ProviderContainer c) {
      c.read(motivoFineSessioneProvider.notifier).imposta('Disattivata.');
      c.read(sessioneProvider.notifier).chiudi();
      return lascia(tester);
    }

    for (final (nome, scrittura) in [
      ('domanda semplice', false),
      ('operazione in corso', true),
    ]) {
      testWidgets('$nome: si va al login, e la «X» chiede ancora', (
        tester,
      ) async {
        final (c, _) = await _apri(tester);
        final attesa = Completer<void>();
        if (scrittura) {
          unawaited(
            c.read(scrittureInCorsoProvider).segui(() => attesa.future),
          );
        }
        await _tocca(tester, paginaProtetta());
        expect(find.byType(AlertDialog), findsOneWidget);

        await chiudeLaSessione(tester, c);

        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.textContaining('Disattivata.'), findsOneWidget);
        attesa.complete();
        await lascia(tester);

        final chiusura = _Chiusura();
        await lascia(tester);
        expect(find.text(_chiudere), findsOneWidget);
        await _tocca(tester, _resta);
        expect(chiusura.risposta, AppExitResponse.cancel);
      });
    }
  });

  testWidgets('a 150 % la domanda sta nella finestra', (tester) async {
    await _apri(tester, entra: false);
    await a150(tester);

    final chiusura = _Chiusura();
    await lascia(tester);

    expect(tester.takeException(), isNull);
    await _tocca(tester, _resta);
    expect(chiusura.risposta, AppExitResponse.cancel);
  });

  testWidgets('la «X» sulla scelta della password non invia niente', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      entra: false,
      altri: {
        _login: [Risponde.errore(409, 'PRIMO_ACCESSO_RICHIESTO')],
      },
    );
    await accediDalModulo(tester, password: 'Ab3dEf9h');

    final chiusura = _Chiusura();
    await confermaDomanda(tester, 'Chiudi');
    await lascia(tester);

    expect(chiusura.risposta, AppExitResponse.exit);
    expect(server.richiesteA(_primo), isEmpty);
    expect(server.richiesteA(_uscita), isEmpty);
  });
}
