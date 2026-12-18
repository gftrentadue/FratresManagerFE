import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';
import 'package:fratres_manager/core/scala/servizio_scala.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../../sessione_prova.dart';
import '../api/server_finto.dart';

void main() {
  const login = 'POST /accesso';
  const uscita = 'POST /accesso/uscita';
  const put = 'PUT /accesso/scala-testo';

  Risponde ok(int scala) => Risponde.json({'scala_testo': scala});

  /// Server con il login già programmato; [scala] è quella delle preferenze.
  ServerPerPercorso server({
    int scala = 100,
    Map<String, List<Esito>> altri = const {},
  }) => ServerPerPercorso({
    login: [Risponde.json(rispostaAccesso(scalaTesto: scala))],
    ...altri,
  });

  Future<ProviderContainer> entra(
    WidgetTester tester,
    ServerPerPercorso s,
  ) async {
    final c = await apriApp(tester, s);
    await accediDalModulo(tester);
    return c;
  }

  int scalaDi(ProviderContainer c) => c.read(scalaTestoProvider);

  /// Tempo finto che passa a passi da 50 ms, senza pause in più (`avanza` e
  /// `lascia` ne aggiungono), per le prove sui tempi esatti.
  Future<void> passa(WidgetTester tester, Duration durata) async {
    var fatto = Duration.zero;
    while (fatto < durata) {
      await tester.pump(const Duration(milliseconds: 50));
      fatto += const Duration(milliseconds: 50);
    }
  }

  Future<void> piu(WidgetTester tester, [int volte = 1]) =>
      premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd, volte: volte);
  Future<void> meno(WidgetTester tester, [int volte = 1]) =>
      premiScorciatoia(tester, LogicalKeyboardKey.numpadSubtract, volte: volte);

  group('da dove viene la scala (DFE-45)', () {
    testWidgets('senza sessione vale 100 %', (tester) async {
      final c = await apriApp(tester, server());

      expect(scalaDi(c), 100);
      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first)),
        const TextScaler.linear(1),
      );
    });

    testWidgets('dopo il login vale quella delle preferenze dell\'utente', (
      tester,
    ) async {
      final c = await entra(tester, server(scala: 130));

      expect(scalaDi(c), 130);
      expect(
        MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first)),
        const TextScaler.linear(1.3),
      );
    });

    testWidgets('una modifica prima del login vale fino al login, non si '
        'salva e non entra nella sessione', (tester) async {
      final s = server(scala: 100);
      final c = await apriApp(tester, s);

      await piu(tester, 3);
      expect(scalaDi(c), 150);
      await avanza(tester, const Duration(seconds: 3));
      expect(s.richiesteA(put), isEmpty);

      await accediDalModulo(tester);

      expect(scalaDi(c), 100, reason: 'vale quella delle preferenze');
      await avanza(tester, const Duration(seconds: 3));
      expect(s.richiesteA(put), isEmpty, reason: 'niente da salvare');
    });

    testWidgets('all\'uscita si torna a 100 % e al nuovo accesso vale quella '
        'delle preferenze', (tester) async {
      final s = server(
        scala: 130,
        altri: {
          uscita: [const Risponde(204, '')],
        },
      );
      final c = await entra(tester, s);
      expect(scalaDi(c), 130);

      await tester.tap(paginaProtetta());
      await lascia(tester);

      expect(scalaDi(c), 100);
      expect(s.richiesteA(put), isEmpty);

      s.programma(login, Risponde.json(rispostaAccesso(scalaTesto: 130)));
      await accediDalModulo(tester);
      expect(scalaDi(c), 130);
    });

    testWidgets('se il Server chiude la sessione la scala torna a 100 %', (
      tester,
    ) async {
      final c = await entra(tester, server(scala: 150));
      expect(scalaDi(c), 150);

      c
          .read(sessioneProvider.notifier)
          .chiudiPerErrore(
            const ErroreServer(
              statoHttp: 401,
              codice: 'NON_AUTENTICATO',
              messaggio: 'Sessione chiusa.',
            ),
            c.read(sessioneProvider)!.token,
          );
      await lascia(tester);

      expect(scalaDi(c), 100);
    });
  });

  group('salvataggio sul Server (DFE-46)', () {
    testWidgets('più modifiche, un solo invio dopo circa 1 s con il valore '
        'finale', (tester) async {
      final s = server(
        altri: {
          put: [ok(150)],
        },
      );
      final c = await entra(tester, s);

      await piu(tester, 3);
      await passa(tester, const Duration(milliseconds: 900));
      expect(s.richiesteA(put), isEmpty, reason: 'si aspetta un secondo');

      await passa(tester, const Duration(milliseconds: 300));

      final richieste = s.richiesteA(put);
      expect(richieste, hasLength(1));
      expect(richieste.single.corpo, {'scala_testo': 150});
      expect(
        richieste.single.intestazione('Authorization'),
        startsWith('Bearer '),
      );
      expect(
        richieste.single.intestazione('X-Dispositivo'),
        dispositivoDiProva,
      );
      expect(
        richieste.single.intestazione('X-Operazione'),
        isNull,
        reason: 'il PUT della scala non è un\'operazione (README del backend)',
      );
      expect(c.read(servizioScalaProvider).nonSalvata, isFalse);
    });

    testWidgets('se il valore torna a quello del Server non si invia niente', (
      tester,
    ) async {
      final s = server();
      await entra(tester, s);

      await piu(tester);
      await meno(tester);
      await avanza(tester, const Duration(seconds: 3));

      expect(s.richiesteA(put), isEmpty);
    });

    testWidgets('una modifica uguale al valore del Server non parte', (
      tester,
    ) async {
      final s = server(scala: 130);
      await entra(tester, s);

      await meno(tester);
      await piu(tester);
      await avanza(tester, const Duration(seconds: 3));

      expect(s.richiesteA(put), isEmpty);
    });

    testWidgets('dopo un salvataggio la modifica successiva parte da sola', (
      tester,
    ) async {
      final s = server(
        altri: {
          put: [ok(115), ok(85)],
        },
      );
      await entra(tester, s);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 2));
      await meno(tester, 2);
      await avanza(tester, const Duration(seconds: 2));

      expect(
        [for (final r in s.richiesteA(put)) (r.corpo! as Map)['scala_testo']],
        [115, 85],
      );
    });

    testWidgets('rete caduta: tre tentativi con pause di 1 s e 3 s, poi '
        'riesce', (tester) async {
      final s = server(
        altri: {
          put: [Fallisce.connessione(), Fallisce.timeoutRicezione(), ok(115)],
        },
      );
      final c = await entra(tester, s);

      await piu(tester);
      await passa(tester, const Duration(milliseconds: 1500));
      expect(s.richiesteA(put), hasLength(1));

      await passa(tester, const Duration(seconds: 1));
      expect(s.richiesteA(put), hasLength(2), reason: 'dopo 1 s di pausa');

      await passa(tester, const Duration(seconds: 1));
      expect(s.richiesteA(put), hasLength(2), reason: 'la pausa è di 3 s');

      await passa(tester, const Duration(seconds: 2));
      expect(s.richiesteA(put), hasLength(3));
      expect(c.read(servizioScalaProvider).nonSalvata, isFalse);
      expect(
        find.byKey(const ValueKey('avviso-scala-non-salvata')),
        findsNothing,
      );
    });

    testWidgets('tre tentativi falliti: la scala resta e compare l\'avviso', (
      tester,
    ) async {
      final s = server(
        altri: {
          put: [
            Fallisce.connessione(),
            Fallisce.connessione(),
            Fallisce.connessione(),
          ],
        },
      );
      final c = await entra(tester, s);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 10));

      expect(s.richiesteA(put), hasLength(3), reason: 'non più di tre');
      expect(scalaDi(c), 115, reason: 'la scala resta applicata');
      expect(c.read(servizioScalaProvider).nonSalvata, isTrue);
      expect(find.text(avvisoScalaNonSalvata), findsOneWidget);
    });

    testWidgets('una risposta del Server (422) non si ripete e mostra '
        'l\'avviso', (tester) async {
      final s = server(
        altri: {
          put: [Risponde.errore(422, 'DATI_NON_VALIDI')],
        },
      );
      final c = await entra(tester, s);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 10));

      expect(s.richiesteA(put), hasLength(1));
      expect(scalaDi(c), 115);
      expect(find.text(avvisoScalaNonSalvata), findsOneWidget);
    });

    testWidgets('l\'avviso sparisce al primo salvataggio riuscito', (
      tester,
    ) async {
      final s = server(
        altri: {
          put: [Risponde.errore(500, 'ERRORE_INTERNO'), ok(130)],
        },
      );
      await entra(tester, s);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 3));
      expect(find.text(avvisoScalaNonSalvata), findsOneWidget);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 3));

      expect(find.text(avvisoScalaNonSalvata), findsNothing);
      expect(s.richiesteA(put), hasLength(2));
    });

    testWidgets('un 401 chiude la sessione, senza avviso della scala', (
      tester,
    ) async {
      final s = server(
        altri: {
          put: [
            Risponde.errore(
              401,
              'NON_AUTENTICATO',
              messaggio: 'Sessione scaduta.',
            ),
          ],
        },
      );
      final c = await entra(tester, s);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 3));

      expect(c.read(sessioneProvider), isNull);
      expect(find.textContaining('La sessione è terminata'), findsOneWidget);
      expect(find.text(avvisoScalaNonSalvata), findsNothing);
      expect(scalaDi(c), 100);
    });

    testWidgets('al ritorno del collegamento si ritenta una scelta non '
        'salvata', (tester) async {
      final s = server(
        altri: {
          put: [Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'), ok(115)],
        },
      );
      final c = await apriApp(
        tester,
        s,
        sostituzioni: [connessioneProvider.overrideWith(_ConnessioneFinta.new)],
      );
      await accediDalModulo(tester);

      await piu(tester);
      await avanza(tester, const Duration(seconds: 3));
      expect(c.read(servizioScalaProvider).nonSalvata, isTrue);
      expect(s.richiesteA(put), hasLength(1));

      final connessione =
          c.read(connessioneProvider.notifier) as _ConnessioneFinta;
      connessione.imposta(
        const NonCollegato(
          motivo: MotivoNonCollegato.serverNonRaggiungibile,
          messaggio: 'Non raggiungibile.',
        ),
      );
      await lascia(tester);
      connessione.imposta(const Collegato());
      await avanza(tester, const Duration(seconds: 2));

      expect(s.richiesteA(put), hasLength(2));
      expect(c.read(servizioScalaProvider).nonSalvata, isFalse);
    });

    testWidgets('un salvataggio in attesa non tocca la sessione di un altro '
        'utente', (tester) async {
      final s = server();
      final c = await entra(tester, s);

      await piu(tester);
      c.read(sessioneProvider.notifier).chiudi();
      c
          .read(sessioneProvider.notifier)
          .apri(sessioneProva(token: 'token-di-un-altro', scalaTesto: 85));
      await avanza(tester, const Duration(seconds: 5));

      expect(s.richiesteA(put), isEmpty);
      expect(scalaDi(c), 85);
    });
  });

  group('«Esci» e salvataggio (DFE-46)', () {
    testWidgets('con una modifica in attesa, prima parte il PUT con il token '
        'della sessione e poi l\'uscita', (tester) async {
      final s = server(
        altri: {
          put: [ok(150)],
          uscita: [const Risponde(204, '')],
        },
      );
      final c = await entra(tester, s);

      await piu(tester, 3);
      await tester.tap(paginaProtetta());
      await lascia(tester);

      final percorsi = [
        for (final r in s.richieste)
          // `/stato` e la lettura dell'elenco con cui si apre la pagina
          // Utenze (P9) non c'entrano con l'ordine di PUT e uscita.
          if (r.uri.path != '/api/v1/stato' && r.uri.path != '/api/v1/utenti')
            '${r.metodo} ${r.uri.path}',
      ];
      expect(percorsi, [
        'POST /api/v1/accesso',
        'PUT /api/v1/accesso/scala-testo',
        'POST /api/v1/accesso/uscita',
      ]);
      final invio = s.richiesteA(put).single;
      expect(invio.corpo, {'scala_testo': 150});
      expect(invio.intestazione('Authorization'), 'Bearer token-di-prova');
      expect(c.read(sessioneProvider), isNull);
      expect(scalaDi(c), 100);
    });

    testWidgets('senza modifiche in attesa non parte nessun PUT', (
      tester,
    ) async {
      final s = server(
        altri: {
          uscita: [const Risponde(204, '')],
        },
      );
      await entra(tester, s);

      await tester.tap(paginaProtetta());
      await lascia(tester);

      expect(s.richiesteA(put), isEmpty);
      expect(s.richiesteA(uscita), hasLength(1));
    });

    testWidgets('se il PUT non riesce, l\'uscita parte comunque e nessun '
        'errore compare', (tester) async {
      final s = server(
        altri: {
          put: [Fallisce.connessione()],
          uscita: [const Risponde(204, '')],
        },
      );
      await entra(tester, s);

      await piu(tester);
      await tester.tap(paginaProtetta());
      await lascia(tester);

      expect(s.richiesteA(uscita), hasLength(1));
      expect(find.textContaining('terminata'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con un invio già in corso, «Esci» lo aspetta e poi manda '
        'il valore finale: mai due PUT insieme', (tester) async {
      final primo = Completer<Esito>();
      final s = server(
        altri: {
          put: [Attende(primo.future), ok(130)],
          uscita: [const Risponde(204, '')],
        },
      );
      await entra(tester, s);

      await piu(tester);
      await passa(tester, const Duration(milliseconds: 1200));
      expect(s.richiesteA(put), hasLength(1), reason: 'il primo è in volo');
      await piu(tester);

      await tester.tap(paginaProtetta());
      await passa(tester, const Duration(milliseconds: 500));
      expect(s.richiesteA(put), hasLength(1), reason: 'si aspetta il primo');
      expect(s.richiesteA(uscita), isEmpty);

      primo.complete(ok(115));
      await lascia(tester);

      expect(s.richiesteA(put), hasLength(2));
      expect((s.richiesteA(put).last.corpo! as Map)['scala_testo'], 130);
      expect(s.richiesteA(uscita), hasLength(1));
    });

    testWidgets('alla chiusura della finestra un PUT che non risponde non '
        'impedisce l\'uscita, entro 3 s in tutto', (tester) async {
      final mai = Completer<Esito>();
      final s = server(
        altri: {
          put: [Attende(mai.future)],
          uscita: [const Risponde(204, '')],
        },
      );
      await entra(tester, s);

      await piu(tester);
      var finita = false;
      unawaited(
        WidgetsBinding.instance.handleRequestAppExit().then(
          (_) => finita = true,
        ),
      );
      await passa(tester, const Duration(milliseconds: 2000));

      expect(s.richiesteA(put), hasLength(1));
      expect(
        s.richiesteA(uscita),
        hasLength(1),
        reason: 'l\'uscita parte a metà del tempo, anche se il PUT è fermo',
      );
      await passa(tester, const Duration(milliseconds: 1500));
      expect(finita, isTrue, reason: 'la chiusura non supera i 3 s');
    });

    testWidgets('alla chiusura della finestra vale la stessa sequenza', (
      tester,
    ) async {
      final s = server(
        altri: {
          put: [ok(115)],
          uscita: [const Risponde(204, '')],
        },
      );
      await entra(tester, s);

      await piu(tester);
      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      await risposta;

      expect(s.richiesteA(put), hasLength(1));
      expect(s.richiesteA(uscita), hasLength(1));
    });
  });
}

/// Il collegamento lo decide la prova: niente `GET /stato` né timer.
class _ConnessioneFinta extends ServizioConnessione {
  @override
  StatoConnessione build() => const Collegato();

  @override
  Future<void> riprovaOra() async {}

  void imposta(StatoConnessione nuovo) => state = nuovo;
}
