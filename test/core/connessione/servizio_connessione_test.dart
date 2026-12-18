import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';

import '../../sessione_prova.dart';
import '../api/server_finto.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';
  final statoOk = Risponde.json({'versione': '0.0.0', 'database': 'ok'});
  const cinqueSecondi = Duration(seconds: 5);

  /// Fa passare il tempo finto e poi lascia correre la richiesta: dio la mette
  /// in coda su timer da zero secondi, che solo `pump(Duration.zero)` fa scattare.
  Future<void> avanza(
    WidgetTester tester, [
    Duration tempo = Duration.zero,
  ]) async {
    await tester.pump(tempo);
    for (var i = 0; i < 10; i++) {
      await tester.pump(Duration.zero);
    }
  }

  /// Prova con l'orologio finto di `testWidgets`. Il contenitore si chiude
  /// dentro la prova: il controllo dei timer pendenti scatta prima dei
  /// `addTearDown`.
  void prova(
    String nome,
    List<Esito> esiti,
    Future<void> Function(
      WidgetTester tester,
      ProviderContainer contenitore,
      ServerFinto server,
    )
    corpo,
  ) {
    testWidgets(nome, (tester) async {
      final server = ServerFinto(esiti);
      final c = ProviderContainer(
        retry: nessunRitento,
        overrides: [
          configurazioneProvider.overrideWithValue(
            Configurazione(
              indirizzoApi: Uri.parse('http://127.0.0.1:8000/api/v1'),
            ),
          ),
          postazioneProvider.overrideWithValue(
            const Postazione(
              idDispositivo: dispositivo,
              nomeComputer: 'PC-PROVA',
            ),
          ),
          adattatoreApiProvider.overrideWithValue(server),
        ],
      );
      // Come nell'app, dove il guscio della connessione guarda lo stato dal
      // primo istante: senza ascoltatore il servizio non partirebbe.
      c.listen(connessioneProvider, (_, _) {});
      try {
        await corpo(tester, c, server);
      } finally {
        c.dispose();
      }
    });
  }

  StatoConnessione stato(ProviderContainer c) => c.read(connessioneProvider);

  prova(
    'parte in verifica e la prima risposta valida dà «collegato»',
    [statoOk],
    (tester, c, server) async {
      expect(stato(c), const InVerifica());
      expect(stato(c).coperto, isTrue);

      await avanza(tester);

      expect(stato(c), const Collegato());
      expect(stato(c).coperto, isFalse);
      final richiesta = server.richieste.single;
      expect(richiesta.metodo, 'GET');
      expect(richiesta.uri.path, '/api/v1/stato');
      expect(richiesta.intestazione('X-Dispositivo'), dispositivo);
      expect(richiesta.intestazione('X-Operazione'), isNull);
    },
  );

  prova(
    'un solo controllo fallito non toglie il collegamento',
    [statoOk, Fallisce.connessione(), statoOk, Fallisce.connessione()],
    (tester, c, server) async {
      await avanza(tester);
      expect(stato(c), const Collegato());

      await avanza(tester, cinqueSecondi);
      expect(stato(c), const Collegato(), reason: 'un errore isolato');

      // Un successo azzera il conteggio: il fallimento dopo è di nuovo isolato.
      await avanza(tester, cinqueSecondi);
      await avanza(tester, cinqueSecondi);
      expect(server.richieste, hasLength(4));
      expect(stato(c), const Collegato());
    },
  );

  prova(
    'due controlli falliti di fila danno «non collegato»',
    [statoOk, Fallisce.connessione(), Fallisce.timeoutRicezione()],
    (tester, c, server) async {
      await avanza(tester);
      await avanza(tester, cinqueSecondi);
      expect(stato(c), const Collegato());

      await avanza(tester, cinqueSecondi);

      final attuale = stato(c);
      expect(attuale, isA<NonCollegato>());
      expect(
        (attuale as NonCollegato).motivo,
        MotivoNonCollegato.serverNonRaggiungibile,
      );
      expect(attuale.coperto, isTrue);
    },
  );

  prova(
    'se il primo controllo fallisce l\'app è subito «non collegato»',
    [Fallisce.connessione()],
    (tester, c, server) async {
      expect(stato(c), const InVerifica());

      await avanza(tester);

      expect(stato(c), isA<NonCollegato>());
      expect(stato(c).coperto, isTrue);
    },
  );

  prova(
    'il 503 del database si distingue dalla rete assente',
    [
      statoOk,
      Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
      Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
      Fallisce.connessione(),
    ],
    (tester, c, server) async {
      await avanza(tester);
      await avanza(tester, cinqueSecondi);
      await avanza(tester, cinqueSecondi);
      final database = stato(c) as NonCollegato;
      expect(database.motivo, MotivoNonCollegato.databaseNonRaggiungibile);
      expect(database.messaggio, contains('database'));

      await avanza(tester, cinqueSecondi);
      final rete = stato(c) as NonCollegato;
      expect(rete.motivo, MotivoNonCollegato.serverNonRaggiungibile);
      expect(rete.messaggio, isNot(contains('database')));
    },
  );

  group('risposte inattese (DFE-36)', () {
    prova('un altro errore del Server', [Risponde.errore(404, 'NON_TROVATO')], (
      tester,
      c,
      server,
    ) async {
      await avanza(tester);
      final attuale = stato(c) as NonCollegato;
      expect(attuale.motivo, MotivoNonCollegato.rispostaInattesa);
      expect(attuale.messaggio, contains('stato 404'));
    });

    prova(
      'una pagina che non è la busta degli errori',
      [const Risponde(502, '<html>Bad gateway</html>')],
      (tester, c, server) async {
        await avanza(tester);
        final attuale = stato(c) as NonCollegato;
        expect(attuale.motivo, MotivoNonCollegato.rispostaInattesa);
        expect(attuale.messaggio, contains('stato 502'));
      },
    );

    prova(
      'un 200 con un corpo diverso da quello atteso',
      [
        Risponde.json({'altro': 1}),
      ],
      (tester, c, server) async {
        await avanza(tester);
        expect(stato(c), isA<NonCollegato>());
        expect(
          (stato(c) as NonCollegato).motivo,
          MotivoNonCollegato.rispostaInattesa,
        );
      },
    );

    prova(
      'un 200 con il database che non è «ok»',
      [
        Risponde.json({'versione': '0.0.0', 'database': 'giù'}),
      ],
      (tester, c, server) async {
        await avanza(tester);
        expect(stato(c), isA<NonCollegato>());
      },
    );

    prova(
      'un certificato rifiutato ha il suo motivo',
      [Fallisce.certificato()],
      (tester, c, server) async {
        await avanza(tester);
        final attuale = stato(c) as NonCollegato;
        expect(attuale.motivo, MotivoNonCollegato.certificatoNonValido);
        expect(attuale.messaggio, contains('certificato'));
      },
    );
  });

  prova(
    'al ritorno del Server basta un controllo riuscito',
    [Fallisce.connessione(), statoOk],
    (tester, c, server) async {
      await avanza(tester);
      expect(stato(c), isA<NonCollegato>());

      await avanza(tester, cinqueSecondi);

      expect(stato(c), const Collegato());
    },
  );

  prova(
    '«Riprova ora» controlla subito, senza aspettare il timer',
    [Fallisce.connessione(), statoOk],
    (tester, c, server) async {
      await avanza(tester);
      expect(stato(c), isA<NonCollegato>());

      unawaited(c.read(connessioneProvider.notifier).riprovaOra());
      await avanza(tester);

      expect(server.richieste, hasLength(2));
      expect(stato(c), const Collegato());
    },
  );

  prova(
    'durante «Riprova ora» lo stato resta coperto e un secondo clic non fa '
    'una seconda richiesta',
    [Fallisce.connessione()],
    (tester, c, server) async {
      await avanza(tester);
      final primo = stato(c) as NonCollegato;
      expect(primo.verificaInCorso, isFalse);

      // La risposta arriva solo quando la prova la completa.
      final risposta = Completer<Esito>();
      server.accoda(Attende(risposta.future));
      final notificatore = c.read(connessioneProvider.notifier);
      unawaited(notificatore.riprovaOra());
      await avanza(tester);

      final incorso = stato(c) as NonCollegato;
      expect(incorso.verificaInCorso, isTrue);
      expect(incorso.coperto, isTrue);
      expect(incorso.motivo, primo.motivo);

      unawaited(notificatore.riprovaOra());
      await avanza(tester);
      expect(server.richieste, hasLength(2));

      risposta.complete(statoOk);
      await avanza(tester);
      expect(stato(c), const Collegato());
    },
  );

  prova('se una richiesta è ancora in volo lo scatto del timer si salta', [], (
    tester,
    c,
    server,
  ) async {
    final risposta = Completer<Esito>();
    server.accoda(Attende(risposta.future));
    await avanza(tester);
    expect(server.richieste, hasLength(1));
    expect(stato(c), const InVerifica());

    await avanza(tester, cinqueSecondi);
    await avanza(tester, cinqueSecondi);
    expect(server.richieste, hasLength(1), reason: 'niente richieste doppie');

    risposta.complete(statoOk);
    server.accoda(statoOk);
    await avanza(tester);
    expect(stato(c), const Collegato());

    await avanza(tester, cinqueSecondi);
    expect(server.richieste, hasLength(2), reason: 'il timer riprende');
  });

  prova('non si ferma quando la sessione finisce', [statoOk, statoOk], (
    tester,
    c,
    server,
  ) async {
    c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'abc'));
    await avanza(tester);
    c.read(sessioneProvider.notifier).chiudi();
    await avanza(tester, cinqueSecondi);

    expect(server.richieste, hasLength(2));
    expect(stato(c), const Collegato());
  });

  prova('chiudere il contenitore ferma il timer', [statoOk], (
    tester,
    c,
    server,
  ) async {
    await avanza(tester);
    c.dispose();
    await avanza(tester, cinqueSecondi * 3);

    expect(server.richieste, hasLength(1));
  });
}
