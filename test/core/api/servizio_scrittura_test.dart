import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';

import 'server_finto.dart';

void main() {
  final oraAzione = DateTime.utc(2026, 12, 16, 9, 30);
  var ora = oraAzione;
  final pause = <Duration>[];

  setUp(() {
    ora = oraAzione;
    pause.clear();
  });

  ({ServizioScrittura servizio, ServerFinto server}) prepara(
    List<Esito> esiti,
  ) {
    final server = ServerFinto(esiti);
    final client = ClientApi(
      indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
      idDispositivo: '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73',
      token: () => 'token',
      sessioneNonValida: (_, _) {},
      adattatore: server,
    );
    final servizio = ServizioScrittura(
      client,
      orologio: () => ora,
      attendi: (durata) async => pause.add(durata),
    );
    return (servizio: servizio, server: server);
  }

  final riuscita = Risponde.json({'id': 'abc', 'versione': 2});

  group('operazione nuova', () {
    test('ha un UUID nuovo a ogni volta e l\'ora dell\'azione', () {
      final (:servizio, server: _) = prepara([]);

      final a = servizio.nuovaOperazione();
      ora = ora.add(const Duration(minutes: 1));
      final b = servizio.nuovaOperazione();

      expect(a.id, isNot(b.id));
      expect(
        a.id,
        matches(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      );
      expect(a.oraModifica, oraAzione);
      expect(b.oraModifica, oraAzione.add(const Duration(minutes: 1)));
    });
  });

  group('una scrittura che riesce', () {
    test(
      'ha X-Operazione, ora_modifica con offset e versione nel corpo',
      () async {
        final (:servizio, :server) = prepara([riuscita]);
        final operazione = servizio.nuovaOperazione();

        final risposta = await servizio.esegui(
          'PATCH',
          '/utenti/xyz',
          operazione: operazione,
          corpo: {'nome': 'Prova'},
          versione: 1,
        );

        final r = server.richieste.single;
        expect(r.metodo, 'PATCH');
        expect(r.uri.path, '/api/v1/utenti/xyz');
        expect(r.intestazione('X-Operazione'), operazione.id);
        expect(r.intestazione('X-Dispositivo'), isNotNull);
        expect(r.corpo, {
          'nome': 'Prova',
          'ora_modifica': formattaDataOra(oraAzione),
          'versione': 1,
        });
        expect(
          (r.corpo! as Map<String, Object?>)['ora_modifica'],
          matches(r'[+-]\d\d:\d\d$'),
        );
        expect(risposta.id, 'abc');
        expect(risposta.versione, 2);
        expect(risposta.avviso, isNull);
        expect(risposta.richiedeRilettura(1), isFalse);
      },
    );

    test('una creazione non ha versione', () async {
      final (:servizio, :server) = prepara([
        Risponde.json({'id': 'nuovo', 'versione': 1}, stato: 201),
      ]);

      await servizio.esegui(
        'POST',
        '/utenti',
        operazione: servizio.nuovaOperazione(),
        corpo: {'nome_utente': 'prova'},
      );

      expect(
        (server.richieste.single.corpo! as Map<String, Object?>).keys,
        unorderedEquals(['nome_utente', 'ora_modifica']),
      );
    });

    test('l\'avviso si legge come informazione, non come errore', () async {
      final (:servizio, server: _) = prepara([
        Risponde.json({
          'id': 'abc',
          'versione': 3,
          'avviso': {
            'codice': 'PC_GIA_REVOCATO',
            'messaggio': 'Il PC era già revocato.',
          },
        }),
      ]);

      final risposta = await servizio.esegui(
        'POST',
        '/dispositivi/abc/revoca',
        operazione: servizio.nuovaOperazione(),
      );

      expect(risposta.avviso?.codice, 'PC_GIA_REVOCATO');
      expect(risposta.avviso?.messaggio, 'Il PC era già revocato.');
      expect(risposta.dati['id'], 'abc');
    });

    test(
      'una versione diversa da quella inviata più uno chiede di rileggere',
      () async {
        final (:servizio, server: _) = prepara([
          Risponde.json({'id': 'abc', 'versione': 5}),
        ]);

        final risposta = await servizio.esegui(
          'PATCH',
          '/utenti/abc',
          operazione: servizio.nuovaOperazione(),
          versione: 2,
        );

        expect(risposta.richiedeRilettura(2), isTrue);
      },
    );

    test('una risposta senza id e versione non è valida', () async {
      final (:servizio, server: _) = prepara([
        Risponde.json({'ok': true}),
      ]);

      await expectLater(
        servizio.esegui(
          'POST',
          '/utenti',
          operazione: servizio.nuovaOperazione(),
        ),
        throwsA(isA<ErroreRispostaNonValida>()),
      );
    });
  });

  group('dopo un errore di rete', () {
    test('ripete con lo stesso X-Operazione e la stessa ora, con le pause '
        'di 1 e 3 secondi', () async {
      final (:servizio, :server) = prepara([
        Fallisce.timeoutRicezione(),
        Fallisce.socketCaduta(),
        riuscita,
      ]);
      final operazione = servizio.nuovaOperazione();
      ora = ora.add(const Duration(minutes: 5)); // passa tempo tra i tentativi

      final risposta = await servizio.esegui(
        'POST',
        '/utenti',
        operazione: operazione,
        corpo: {'nome_utente': 'prova'},
      );

      expect(risposta.versione, 2);
      expect(server.richieste, hasLength(3));
      expect(
        server.richieste.map((r) => r.intestazione('X-Operazione')),
        everyElement(operazione.id),
      );
      expect(
        server.richieste.map((r) => r.corpo),
        everyElement(server.richieste.first.corpo),
      );
      expect(pause, [const Duration(seconds: 1), const Duration(seconds: 3)]);
      // L'ora è quella dell'azione dell'operatore, non quella dei tentativi.
      expect(
        server.richieste.map(
          (r) => (r.corpo! as Map<String, Object?>)['ora_modifica'],
        ),
        everyElement(formattaDataOra(oraAzione)),
      );
    });

    test('dopo tre tentativi si arrende con l\'errore di rete', () async {
      final (:servizio, :server) = prepara([
        Fallisce.connessione(),
        Fallisce.connessione(),
        Fallisce.connessione(),
      ]);

      await expectLater(
        servizio.esegui(
          'POST',
          '/utenti',
          operazione: servizio.nuovaOperazione(),
        ),
        throwsA(isA<ErroreRete>()),
      );

      expect(server.richieste, hasLength(3));
      expect(pause, hasLength(2));
    });

    test('il «Riprova» dell\'operatore, con la stessa operazione, riusa '
        'UUID e ora', () async {
      final (:servizio, :server) = prepara([
        Fallisce.connessione(),
        Fallisce.connessione(),
        Fallisce.connessione(),
        riuscita,
      ]);
      final operazione = servizio.nuovaOperazione();

      await expectLater(
        servizio.esegui('POST', '/utenti', operazione: operazione),
        throwsA(isA<ErroreRete>()),
      );
      ora = ora.add(const Duration(minutes: 10));
      await servizio.esegui('POST', '/utenti', operazione: operazione);

      expect(server.richieste, hasLength(4));
      expect(
        server.richieste.map((r) => r.intestazione('X-Operazione')).toSet(),
        {operazione.id},
      );
      expect(
        server.richieste.map((r) => r.corpo),
        everyElement(server.richieste.first.corpo),
      );
    });

    test('un\'operazione nuova ha un UUID nuovo', () async {
      final (:servizio, :server) = prepara([riuscita, riuscita]);

      await servizio.esegui(
        'POST',
        '/utenti',
        operazione: servizio.nuovaOperazione(),
      );
      await servizio.esegui(
        'POST',
        '/utenti',
        operazione: servizio.nuovaOperazione(),
      );

      expect(
        server.richieste.map((r) => r.intestazione('X-Operazione')).toSet(),
        hasLength(2),
      );
    });

    test('un certificato rifiutato non si ripete', () async {
      final (:servizio, :server) = prepara([Fallisce.certificato()]);

      await expectLater(
        servizio.esegui(
          'POST',
          '/utenti',
          operazione: servizio.nuovaOperazione(),
        ),
        throwsA(
          isA<ErroreRete>().having((e) => e.certificatoNonValido, 'cert', true),
        ),
      );

      expect(server.richieste, hasLength(1));
      expect(pause, isEmpty);
    });
  });

  group('un errore del Server non si ripete da sé', () {
    for (final (stato, codice) in [
      (422, 'DATI_NON_VALIDI'),
      (403, 'PERMESSO_NEGATO'),
      (409, 'NOME_UTENTE_GIA_USATO'),
      (500, 'ERRORE_INTERNO'),
      (503, 'DATABASE_NON_RAGGIUNGIBILE'),
    ]) {
      test('$stato $codice: una sola richiesta', () async {
        final (:servizio, :server) = prepara([Risponde.errore(stato, codice)]);

        await expectLater(
          servizio.esegui(
            'POST',
            '/utenti',
            operazione: servizio.nuovaOperazione(),
          ),
          throwsA(
            isA<ErroreServer>()
                .having((e) => e.statoHttp, 'stato', stato)
                .having((e) => e.codice, 'codice', codice),
          ),
        );

        expect(server.richieste, hasLength(1));
        expect(pause, isEmpty);
      });
    }
  });

  group('lavoro in sospeso', () {
    test('si conferma e si reinvia con lo stesso X-Operazione', () async {
      final (:servizio, :server) = prepara([
        Risponde.errore(
          409,
          'LAVORO_IN_SOSPESO',
          dettagli: [
            {'dispositivo': 'PC-1', 'operazioni': 2, 'silenzioso': false},
          ],
        ),
        riuscita,
      ]);
      final operazione = servizio.nuovaOperazione();

      try {
        await servizio.esegui(
          'POST',
          '/utenti/abc/disattivazione',
          operazione: operazione,
        );
        fail('doveva chiedere la conferma');
      } on ErroreServer catch (e) {
        expect(e.codice, 'LAVORO_IN_SOSPESO');
        final voce = (e.dettagli! as List<Object?>).single;
        expect((voce! as Map<String, Object?>)['operazioni'], 2);
      }
      await servizio.esegui(
        'POST',
        '/utenti/abc/disattivazione',
        operazione: operazione,
        corpo: {'conferma_lavoro_in_sospeso': true},
      );

      expect(
        server.richieste.map((r) => r.intestazione('X-Operazione')).toSet(),
        {operazione.id},
      );
      expect(
        (server.richieste[0].corpo! as Map<String, Object?>).containsKey(
          'conferma_lavoro_in_sospeso',
        ),
        isFalse,
      );
      expect(
        (server.richieste[1].corpo!
            as Map<String, Object?>)['conferma_lavoro_in_sospeso'],
        isTrue,
      );
      expect(
        (server.richieste[1].corpo! as Map<String, Object?>)['ora_modifica'],
        (server.richieste[0].corpo! as Map<String, Object?>)['ora_modifica'],
      );
    });
  });
}
