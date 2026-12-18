import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';

import 'server_finto.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';

  String? token;
  final sessioniChiuse = <ErroreServer>[];
  String? tokenDellaChiusura;

  setUp(() {
    token = null;
    sessioniChiuse.clear();
    tokenDellaChiusura = null;
  });

  ClientApi cliente(ServerFinto server) => ClientApi(
    indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
    idDispositivo: dispositivo,
    token: () => token,
    sessioneNonValida: (errore, token) {
      sessioniChiuse.add(errore);
      tokenDellaChiusura = token;
    },
    adattatore: server,
  );

  Future<Object?> leggi(ClientApi c, String percorso) =>
      c.chiedi<Object?>('GET', percorso, converti: (json) => json);

  group('intestazioni e indirizzo', () {
    test(
      'X-Dispositivo c\'è anche prima del login, Authorization no',
      () async {
        final server = ServerFinto([
          Risponde.json({'versione': '1'}),
        ]);

        await leggi(cliente(server), '/stato');

        final r = server.richieste.single;
        expect(r.uri.toString(), 'http://127.0.0.1:8000/api/v1/stato');
        expect(r.intestazione('X-Dispositivo'), dispositivo);
        expect(r.intestazione('Authorization'), isNull);
        expect(r.intestazione('X-Operazione'), isNull);
      },
    );

    test('dopo il login c\'è Authorization e il token si rilegge a ogni '
        'richiesta', () async {
      final server = ServerFinto([
        Risponde.json({}),
        Risponde.json({}),
        Risponde.json({}),
      ]);
      final c = cliente(server);

      token = 'primo';
      await leggi(c, '/utenti');
      token = 'secondo';
      await leggi(c, '/utenti');
      token = null; // dopo l'uscita
      await leggi(c, '/utenti');

      expect(server.richieste.map((r) => r.intestazione('Authorization')), [
        'Bearer primo',
        'Bearer secondo',
        null,
      ]);
      expect(
        server.richieste.map((r) => r.intestazione('X-Dispositivo')),
        everyElement(dispositivo),
      );
    });

    test('X-Operazione c\'è solo se la passa chi scrive', () async {
      final server = ServerFinto([Risponde.json({}), Risponde.json({})]);
      final c = cliente(server);

      await c.chiedi<Object?>(
        'POST',
        '/accesso/uscita',
        converti: (json) => json,
      );
      await c.chiedi<Object?>(
        'POST',
        '/utenti',
        corpo: {'a': 1},
        idOperazione: 'op-1',
        converti: (json) => json,
      );

      expect(server.richieste[0].intestazione('X-Operazione'), isNull);
      expect(server.richieste[1].intestazione('X-Operazione'), 'op-1');
    });

    test('il corpo parte in JSON', () async {
      final server = ServerFinto([Risponde.json({})]);

      await cliente(server).chiedi<Object?>(
        'POST',
        '/accesso',
        corpo: {'nome_utente': 'prova', 'password': 'x'},
        converti: (json) => json,
      );

      expect(server.richieste.single.corpo, {
        'nome_utente': 'prova',
        'password': 'x',
      });
      expect(
        server.richieste.single.intestazione('Content-Type'),
        contains('application/json'),
      );
    });

    test('i parametri si scrivono nell\'indirizzo, il «+» come %2B e quelli '
        'nulli si saltano', () async {
      final server = ServerFinto([Risponde.json({})]);

      await cliente(server).chiedi<Object?>(
        'GET',
        '/registro',
        parametri: {
          'dal': '2026-12-16T00:00:00+01:00',
          'tabella': null,
          'limite': 50,
        },
        converti: (json) => json,
      );

      final testo = server.richieste.single.uri.toString();
      expect(testo, contains('dal=2026-12-16T00%3A00%3A00%2B01%3A00'));
      expect(testo, contains('limite=50'));
      expect(testo, isNot(contains('tabella')));
    });
  });

  group('risposte riuscite', () {
    test('converte il JSON nel tipo voluto', () async {
      final server = ServerFinto([
        Risponde.json({'versione': '0.1.0'}),
      ]);

      final versione = await cliente(server).chiedi<String>(
        'GET',
        '/stato',
        converti: (json) =>
            (json! as Map<String, Object?>)['versione']! as String,
      );

      expect(versione, '0.1.0');
    });

    test('un corpo vuoto arriva come null', () async {
      final server = ServerFinto([const Risponde(204, '')]);

      expect(await leggi(cliente(server), '/accesso/uscita'), isNull);
    });

    test(
      'un JSON diverso da quello atteso è una risposta non valida',
      () async {
        final server = ServerFinto([
          Risponde.json(['non', 'una', 'mappa']),
        ]);

        await expectLater(
          cliente(server).chiedi<String>(
            'GET',
            '/stato',
            converti: (json) =>
                (json! as Map<String, Object?>)['versione']! as String,
          ),
          throwsA(
            isA<ErroreRispostaNonValida>().having(
              (e) => e.statoHttp,
              'stato',
              200,
            ),
          ),
        );
      },
    );

    test('un corpo che non è JSON è una risposta non valida', () async {
      final server = ServerFinto([const Risponde(200, '<html>no</html>')]);

      await expectLater(
        leggi(cliente(server), '/stato'),
        throwsA(isA<ErroreRispostaNonValida>()),
      );
    });
  });

  group('errori del Server', () {
    test('con dettagli in lista', () async {
      final server = ServerFinto([
        Risponde.errore(
          422,
          'DATI_NON_VALIDI',
          messaggio: 'Dati non validi.',
          dettagli: [
            {'campo': 'nome', 'motivo': 'obbligatorio'},
          ],
        ),
      ]);

      await expectLater(
        leggi(cliente(server), '/utenti'),
        throwsA(
          isA<ErroreServer>()
              .having((e) => e.statoHttp, 'stato', 422)
              .having((e) => e.codice, 'codice', 'DATI_NON_VALIDI')
              .having((e) => e.messaggio, 'messaggio', 'Dati non validi.')
              .having((e) => e.dettagli, 'dettagli', isA<List<Object?>>()),
        ),
      );
    });

    test('con dettagli a oggetto (LAVORO_IN_SOSPESO)', () async {
      final server = ServerFinto([
        Risponde.errore(
          409,
          'LAVORO_IN_SOSPESO',
          dettagli: {
            'dispositivo': 'PC-1',
            'operazioni': 3,
            'silenzioso': false,
          },
        ),
      ]);

      await expectLater(
        leggi(cliente(server), '/utenti'),
        throwsA(
          isA<ErroreServer>().having((e) => e.dettagli, 'dettagli', {
            'dispositivo': 'PC-1',
            'operazioni': 3,
            'silenzioso': false,
          }),
        ),
      );
    });

    test('senza dettagli', () async {
      final server = ServerFinto([Risponde.errore(404, 'NON_TROVATO')]);

      await expectLater(
        leggi(cliente(server), '/utenti/x'),
        throwsA(
          isA<ErroreServer>()
              .having((e) => e.codice, 'codice', 'NON_TROVATO')
              .having((e) => e.dettagli, 'dettagli', isNull),
        ),
      );
    });

    test('503 e rete assente sono errori diversi', () async {
      final server = ServerFinto([
        Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
        Fallisce.connessione(),
      ]);
      final c = cliente(server);

      await expectLater(
        leggi(c, '/stato'),
        throwsA(isA<ErroreServer>().having((e) => e.statoHttp, 'stato', 503)),
      );
      await expectLater(leggi(c, '/stato'), throwsA(isA<ErroreRete>()));
    });

    test('una pagina d\'errore di un intermediario non è la busta', () async {
      final server = ServerFinto([
        const Risponde(502, '<html>Bad Gateway</html>'),
        const Risponde(500, '{"errore": "testo"}'),
      ]);
      final c = cliente(server);

      for (final stato in [502, 500]) {
        await expectLater(
          leggi(c, '/stato'),
          throwsA(
            isA<ErroreRispostaNonValida>().having(
              (e) => e.statoHttp,
              'stato',
              stato,
            ),
          ),
        );
      }
    });

    test('il messaggio non contiene mai ciò che si è inviato', () async {
      final server = ServerFinto([
        Risponde.errore(
          401,
          'CREDENZIALI_NON_VALIDE',
          messaggio: 'Credenziali non valide.',
        ),
      ]);

      await expectLater(
        cliente(server).chiedi<Object?>(
          'POST',
          '/accesso',
          corpo: {'nome_utente': 'prova', 'password': 'segreta-123'},
          converti: (json) => json,
        ),
        throwsA(
          isA<ErroreServer>().having(
            (e) => '${e.messaggio} ${e.codice} $e',
            'testo',
            isNot(contains('segreta-123')),
          ),
        ),
      );
    });
  });

  group('sessione non più valida (DFE-28)', () {
    test('401 NON_AUTENTICATO con il token avvisa l\'app', () async {
      token = 'scaduto';
      final server = ServerFinto([Risponde.errore(401, 'NON_AUTENTICATO')]);

      await expectLater(
        leggi(cliente(server), '/utenti'),
        throwsA(isA<ErroreServer>()),
      );

      expect(sessioniChiuse.single.codice, 'NON_AUTENTICATO');
    });

    test('la funzione riceve il token usato dalla richiesta, non quello '
        'attuale (DFE-39)', () async {
      token = 'vecchio';
      final risposta = Completer<Esito>();
      final server = ServerFinto([Attende(risposta.future)]);
      final richiesta = leggi(cliente(server), '/utenti');
      // Aspetta che la richiesta sia partita, poi un nuovo accesso.
      while (server.richieste.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      token = 'nuovo';
      risposta.complete(Risponde.errore(401, 'NON_AUTENTICATO'));

      await expectLater(richiesta, throwsA(isA<ErroreServer>()));

      expect(tokenDellaChiusura, 'vecchio');
    });

    test('con un token esplicito si manda quello e non si chiude niente '
        '(DFE-41)', () async {
      token = null; // la sessione locale è già chiusa
      final server = ServerFinto([Risponde.errore(401, 'NON_AUTENTICATO')]);

      await expectLater(
        cliente(server).chiedi<Object?>(
          'POST',
          '/accesso/uscita',
          converti: (json) => json,
          tokenEsplicito: 'da-uscire',
        ),
        throwsA(isA<ErroreServer>()),
      );

      expect(
        server.richieste.single.intestazione('Authorization'),
        'Bearer da-uscire',
      );
      expect(sessioniChiuse, isEmpty);
    });

    test('403 DISPOSITIVO_REVOCATO avvisa l\'app', () async {
      token = 'valido';
      final server = ServerFinto([
        Risponde.errore(403, 'DISPOSITIVO_REVOCATO'),
      ]);

      await expectLater(
        leggi(cliente(server), '/utenti'),
        throwsA(isA<ErroreServer>()),
      );

      expect(sessioniChiuse.single.codice, 'DISPOSITIVO_REVOCATO');
    });

    test('401 CREDENZIALI_NON_VALIDE al login non chiude niente', () async {
      final server = ServerFinto([
        Risponde.errore(401, 'CREDENZIALI_NON_VALIDE'),
      ]);

      await expectLater(
        cliente(server).chiedi<Object?>(
          'POST',
          '/accesso',
          corpo: {},
          converti: (json) => json,
        ),
        throwsA(isA<ErroreServer>()),
      );

      expect(sessioniChiuse, isEmpty);
    });

    test('senza token non c\'è nessuna sessione da chiudere', () async {
      final server = ServerFinto([Risponde.errore(401, 'NON_AUTENTICATO')]);

      await expectLater(
        leggi(cliente(server), '/utenti'),
        throwsA(isA<ErroreServer>()),
      );

      expect(sessioniChiuse, isEmpty);
    });

    test('gli altri errori 403 e 401 non la chiudono', () async {
      token = 'valido';
      final server = ServerFinto([
        Risponde.errore(403, 'PERMESSO_NEGATO'),
        Risponde.errore(403, 'OPERAZIONE_SU_SE_STESSI'),
      ]);
      final c = cliente(server);

      await expectLater(leggi(c, '/utenti'), throwsA(isA<ErroreServer>()));
      await expectLater(leggi(c, '/utenti'), throwsA(isA<ErroreServer>()));

      expect(sessioniChiuse, isEmpty);
    });
  });

  group('rete', () {
    test('ogni modo di non raggiungere il Server è un ErroreRete', () async {
      final server = ServerFinto([
        Fallisce.connessione(),
        Fallisce.timeoutRicezione(),
        Fallisce.socketCaduta(),
        Fallisce.certificato(),
      ]);
      final c = cliente(server);

      final errori = <ErroreRete>[];
      for (var i = 0; i < 4; i++) {
        try {
          await leggi(c, '/stato');
          fail('doveva fallire');
        } on ErroreRete catch (e) {
          errori.add(e);
        }
      }

      expect(errori.map((e) => e.timeout), [false, true, false, false]);
      expect(errori.map((e) => e.certificatoNonValido), [
        false,
        false,
        false,
        true,
      ]);
      expect(errori.map((e) => e.ritentabile), [true, true, true, false]);
    });

    test('i messaggi si distinguono e sono in italiano', () {
      expect(const ErroreRete().messaggio, contains('raggiungere il Server'));
      expect(const ErroreRete(timeout: true).messaggio, contains('in tempo'));
      expect(
        const ErroreRete(certificatoNonValido: true).messaggio,
        contains('certificato'),
      );
    });
  });
}
