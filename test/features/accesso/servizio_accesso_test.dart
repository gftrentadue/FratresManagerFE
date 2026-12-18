import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';
import 'package:fratres_manager/features/accesso/dati/repository_accesso.dart';
import 'package:fratres_manager/features/accesso/dati/servizio_accesso.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';
  const passwordDiProva = 'Password-di-prova1';
  const login = 'POST /accesso';
  const primo = 'POST /accesso/primo';
  const uscita = 'POST /accesso/uscita';

  ProviderContainer contenitore(
    ServerPerPercorso server, {
    List<Override> altre = const [],
  }) {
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
        ...altre,
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  ServizioAccesso servizio(ProviderContainer c) =>
      c.read(servizioAccessoProvider.notifier);

  Future<void> accedi(
    ProviderContainer c, {
    String password = passwordDiProva,
  }) => servizio(c).accedi(nomeUtente: 'mario.rossi', password: password);

  group('login', () {
    test('un login riuscito apre la sessione e manda il nome del PC', () async {
      final server = ServerPerPercorso({
        login: [Risponde.json(rispostaAccesso(token: 'abc'))],
      });
      final c = contenitore(server);

      await accedi(c);

      expect(c.read(sessioneProvider)?.token, 'abc');
      expect(c.read(tokenSessioneProvider), 'abc');
      expect(c.read(servizioAccessoProvider).inCorso, isFalse);
      expect(c.read(servizioAccessoProvider).errore, isNull);
      expect(server.richiesteA(login).single.corpo, {
        'nome_utente': 'mario.rossi',
        'password': passwordDiProva,
        'nome_dispositivo': 'PC-PROVA',
      });
    });

    test('un login riuscito toglie il motivo della sessione finita', () async {
      final server = ServerPerPercorso({
        login: [Risponde.json(rispostaAccesso())],
      });
      final c = contenitore(server);
      c.read(motivoFineSessioneProvider.notifier).imposta('Disattivata.');

      await accedi(c);

      expect(c.read(motivoFineSessioneProvider), isNull);
    });

    for (final (stato, codice) in [
      (401, 'CREDENZIALI_NON_VALIDE'),
      (423, 'UTENZA_BLOCCATA'),
      (403, 'DISPOSITIVO_REVOCATO'),
      (403, 'UTENZA_DISATTIVATA'),
    ]) {
      test('$stato $codice: nessuna sessione, l\'errore si mostra e non '
          'contiene la password', () async {
        final server = ServerPerPercorso({
          login: [
            Risponde.errore(stato, codice, messaggio: 'Testo del Server.'),
          ],
        });
        final c = contenitore(server);

        await accedi(c);

        expect(c.read(sessioneProvider), isNull);
        final errore = c.read(servizioAccessoProvider).errore;
        expect(errore, isA<ErroreServer>());
        expect((errore! as ErroreServer).codice, codice);
        expect(errore.messaggio, 'Testo del Server.');
        expect(errore.toString(), isNot(contains(passwordDiProva)));
        expect(c.read(motivoFineSessioneProvider), isNull);
        expect(c.read(primoAccessoProvider), isNull);
      });
    }

    test('senza rete l\'errore è quello di rete', () async {
      final server = ServerPerPercorso({
        login: [Fallisce.connessione()],
      });
      final c = contenitore(server);

      await accedi(c);

      expect(c.read(servizioAccessoProvider).errore, isA<ErroreRete>());
      expect(c.read(servizioAccessoProvider).inCorso, isFalse);
    });

    test('un ruolo sconosciuto è un errore e il token non si salva', () async {
      final server = ServerPerPercorso({
        login: [Risponde.json(rispostaAccesso(ruolo: 'SUPERUTENTE'))],
      });
      final c = contenitore(server);

      await accedi(c);

      expect(
        c.read(servizioAccessoProvider).errore,
        isA<ErroreRispostaNonValida>(),
      );
      expect(c.read(sessioneProvider), isNull);
      expect(c.read(tokenSessioneProvider), isNull);
    });

    test('un errore imprevisto non lascia il servizio «in corso»', () async {
      final c = contenitore(
        ServerPerPercorso({}),
        altre: [
          repositoryAccessoProvider.overrideWithValue(
            _RepositoryChePrecipita(),
          ),
        ],
      );

      await expectLater(accedi(c), throwsStateError);

      expect(c.read(servizioAccessoProvider).inCorso, isFalse);
    });

    test(
      'il doppio invio vale una volta: la seconda richiesta non parte',
      () async {
        final risposta = Completer<Esito>();
        final server = ServerPerPercorso({
          login: [Attende(risposta.future)],
        });
        final c = contenitore(server);

        final prima = accedi(c);
        final seconda = accedi(c);
        expect(c.read(servizioAccessoProvider).inCorso, isTrue);
        risposta.complete(Risponde.json(rispostaAccesso(token: 'primo')));
        await Future.wait([prima, seconda]);

        expect(server.richiesteA(login), hasLength(1));
        expect(c.read(sessioneProvider)?.token, 'primo');
      },
    );
  });

  group('primo accesso', () {
    ServerPerPercorso serverConPrimoAccesso(List<Esito> esitiPrimo) =>
        ServerPerPercorso({
          login: [Risponde.errore(409, 'PRIMO_ACCESSO_RICHIESTO')],
          primo: esitiPrimo,
        });

    test(
      'il 409 tiene nome utente e codice in memoria, senza errore',
      () async {
        final c = contenitore(serverConPrimoAccesso([]));

        await accedi(c, password: 'Ab3dEf9h');

        final dati = c.read(primoAccessoProvider)!;
        expect(dati.nomeUtente, 'mario.rossi');
        expect(dati.codice, 'Ab3dEf9h');
        expect(dati.toString(), isNot(contains('Ab3dEf9h')));
        expect(c.read(servizioAccessoProvider).errore, isNull);
        expect(c.read(servizioAccessoProvider).inCorso, isFalse);
        expect(c.read(sessioneProvider), isNull);
      },
    );

    test('la scelta della password entra e si scorda il codice', () async {
      final server = serverConPrimoAccesso([
        Risponde.json(rispostaAccesso(token: 'nuovo')),
      ]);
      final c = contenitore(server);
      await accedi(c, password: 'Ab3dEf9h');

      await servizio(c)
          .primoAccesso(password: 'Nuova-pw-1', confermaPassword: 'Nuova-pw-1');

      expect(server.richiesteA(primo).single.corpo, {
        'nome_utente': 'mario.rossi',
        'codice': 'Ab3dEf9h',
        'password': 'Nuova-pw-1',
        'conferma_password': 'Nuova-pw-1',
        'nome_dispositivo': 'PC-PROVA',
      });
      expect(c.read(sessioneProvider)?.token, 'nuovo');
      expect(c.read(primoAccessoProvider), isNull);
    });

    for (final (stato, codice) in [
      (422, 'PASSWORD_DIVERSE'),
      (422, 'PASSWORD_NON_VALIDA'),
    ]) {
      test('$codice resta sulla schermata e non consuma il codice', () async {
        final c = contenitore(
          serverConPrimoAccesso([Risponde.errore(stato, codice)]),
        );
        await accedi(c, password: 'Ab3dEf9h');

        await servizio(c)
            .primoAccesso(password: 'debole', confermaPassword: 'debole');

        expect(
          haCodice(c.read(servizioAccessoProvider).errore, codice),
          isTrue,
        );
        expect(c.read(primoAccessoProvider)?.codice, 'Ab3dEf9h');
        expect(c.read(sessioneProvider), isNull);
      });
    }

    for (final (stato, codice) in [
      (401, 'CREDENZIALI_NON_VALIDE'),
      (423, 'UTENZA_BLOCCATA'),
      (403, 'DISPOSITIVO_REVOCATO'),
      (403, 'UTENZA_DISATTIVATA'),
    ]) {
      test(
        '$codice riporta al login con il messaggio e scorda il codice',
        () async {
          final c = contenitore(
            serverConPrimoAccesso([Risponde.errore(stato, codice)]),
          );
          await accedi(c, password: 'Ab3dEf9h');

          await servizio(c).primoAccesso(
            password: 'Nuova-pw-1',
            confermaPassword: 'Nuova-pw-1',
          );

          expect(c.read(primoAccessoProvider), isNull);
          expect(
            haCodice(c.read(servizioAccessoProvider).errore, codice),
            isTrue,
          );
        },
      );
    }

    test('senza rete resta sulla schermata col codice', () async {
      final c = contenitore(serverConPrimoAccesso([Fallisce.connessione()]));
      await accedi(c, password: 'Ab3dEf9h');

      await servizio(c)
          .primoAccesso(password: 'Nuova-pw-1', confermaPassword: 'Nuova-pw-1');

      expect(c.read(servizioAccessoProvider).errore, isA<ErroreRete>());
      expect(c.read(primoAccessoProvider)?.codice, 'Ab3dEf9h');
    });

    test('«Indietro» scarta il codice', () async {
      final c = contenitore(serverConPrimoAccesso([]));
      await accedi(c, password: 'Ab3dEf9h');

      servizio(c).annullaPrimoAccesso();

      expect(c.read(primoAccessoProvider), isNull);
      expect(c.read(servizioAccessoProvider).errore, isNull);
    });

    test('senza un primo accesso in corso non parte niente', () async {
      final server = ServerPerPercorso({});
      final c = contenitore(server);

      await servizio(c)
          .primoAccesso(password: 'Nuova-pw-1', confermaPassword: 'Nuova-pw-1');

      expect(server.richieste, isEmpty);
    });
  });

  group('sessione chiusa dal Server (DFE-39)', () {
    test('un 401 di una richiesta col token vecchio non chiude la sessione '
        'nuova', () async {
      final risposta = Completer<Esito>();
      final server = ServerPerPercorso({
        'GET /utenti': [Attende(risposta.future)],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'vecchio'));

      final richiesta = c
          .read(clientApiProvider)
          .chiedi<Object?>('GET', '/utenti', converti: (j) => j);
      while (server.richieste.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'nuovo'));
      risposta.complete(Risponde.errore(401, 'NON_AUTENTICATO'));
      await expectLater(richiesta, throwsA(isA<ErroreServer>()));

      expect(c.read(sessioneProvider)?.token, 'nuovo');
      expect(c.read(motivoFineSessioneProvider), isNull);
    });

    test('un 401 col token attuale la chiude e lascia il motivo', () async {
      final server = ServerPerPercorso({
        'GET /utenti': [
          Risponde.errore(
            403,
            'DISPOSITIVO_REVOCATO',
            messaggio: 'Da questo PC non si può accedere.',
          ),
        ],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'abc'));

      await expectLater(
        c
            .read(clientApiProvider)
            .chiedi<Object?>('GET', '/utenti', converti: (j) => j),
        throwsA(isA<ErroreServer>()),
      );

      expect(c.read(sessioneProvider), isNull);
      expect(
        c.read(motivoFineSessioneProvider),
        'Da questo PC non si può accedere.',
      );
    });
  });

  group('uscita (DFE-41)', () {
    test('la sessione locale si chiude prima della risposta e la richiesta '
        'porta il token', () async {
      final risposta = Completer<Esito>();
      final server = ServerPerPercorso({
        uscita: [Attende(risposta.future)],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'da-uscire'));

      final fatto = servizio(c).esci();
      expect(c.read(sessioneProvider), isNull);
      while (server.richieste.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      risposta.complete(const Risponde(204, ''));
      await fatto;

      final r = server.richiesteA(uscita).single;
      expect(r.intestazione('Authorization'), 'Bearer da-uscire');
      expect(r.corpo, isNull);
      expect(r.intestazione('X-Operazione'), isNull);
    });

    test(
      'con un token già non valido non compare «sessione terminata»',
      () async {
        final server = ServerPerPercorso({
          uscita: [Risponde.errore(401, 'NON_AUTENTICATO')],
        });
        final c = contenitore(server);
        c.read(sessioneProvider.notifier).apri(sessioneProva());

        await servizio(c).esci();

        expect(c.read(sessioneProvider), isNull);
        expect(c.read(motivoFineSessioneProvider), isNull);
      },
    );

    test(
      'se il Server non risponde l\'uscita riesce lo stesso, senza errore',
      () async {
        final server = ServerPerPercorso({
          uscita: [Fallisce.connessione()],
        });
        final c = contenitore(server);
        c.read(sessioneProvider.notifier).apri(sessioneProva());

        await servizio(c).esci();

        expect(c.read(sessioneProvider), isNull);
        expect(c.read(servizioAccessoProvider).errore, isNull);
        expect(
          server.richiesteA(uscita),
          hasLength(1),
          reason: 'un solo tentativo',
        );
      },
    );

    test('non aspetta oltre il limite', () async {
      final server = ServerPerPercorso({
        uscita: [Attende(Completer<Esito>().future)],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva());

      await servizio(c).esci(limite: const Duration(milliseconds: 30));

      expect(c.read(sessioneProvider), isNull);
    });

    test('se si rientra mentre l\'uscita è in corso, la sessione nuova ha la '
        'sua uscita', () async {
      final lenta = Completer<Esito>();
      final server = ServerPerPercorso({
        uscita: [Attende(lenta.future), const Risponde(204, '')],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'vecchio'));

      final prima = servizio(c).esci();
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'nuovo'));
      await servizio(c).uscitaPerChiusura(collegato: true);
      lenta.complete(const Risponde(204, ''));
      await prima;

      expect(
        server.richiesteA(uscita).map((r) => r.intestazione('Authorization')),
        ['Bearer vecchio', 'Bearer nuovo'],
      );
      expect(c.read(sessioneProvider), isNull);
    });

    test('senza sessione non parte niente', () async {
      final server = ServerPerPercorso({});
      final c = contenitore(server);

      await servizio(c).esci();

      expect(server.richieste, isEmpty);
    });

    test('scorda il codice del primo accesso e gli errori', () async {
      final server = ServerPerPercorso({
        uscita: [const Risponde(204, '')],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva());
      c.read(motivoFineSessioneProvider.notifier).imposta('Messaggio vecchio.');

      await servizio(c).esci();

      expect(c.read(motivoFineSessioneProvider), isNull);
      expect(c.read(primoAccessoProvider), isNull);
    });

    test('dopo l\'uscita un nuovo accesso riparte pulito', () async {
      final server = ServerPerPercorso({
        uscita: [const Risponde(204, '')],
        login: [Risponde.json(rispostaAccesso(token: 'secondo'))],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'primo'));

      await servizio(c).esci();
      await accedi(c);

      expect(c.read(sessioneProvider)?.token, 'secondo');
    });
  });

  group('chiusura della finestra (DFE-42)', () {
    test('senza sessione esce subito', () async {
      final server = ServerPerPercorso({});
      final c = contenitore(server);

      await servizio(c).uscitaPerChiusura(collegato: true);

      expect(server.richieste, isEmpty);
    });

    test('senza collegamento esce subito, senza provare', () async {
      final server = ServerPerPercorso({});
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva());

      await servizio(c).uscitaPerChiusura(collegato: false);

      expect(server.richieste, isEmpty);
    });

    test('con sessione e collegamento fa l\'uscita', () async {
      final server = ServerPerPercorso({
        uscita: [const Risponde(204, '')],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'abc'));

      await servizio(c).uscitaPerChiusura(collegato: true);

      expect(
        server.richiesteA(uscita).single.intestazione('Authorization'),
        'Bearer abc',
      );
      expect(c.read(sessioneProvider), isNull);
    });

    test('un secondo clic sulla «X» aspetta la stessa uscita', () async {
      final risposta = Completer<Esito>();
      final server = ServerPerPercorso({
        uscita: [Attende(risposta.future)],
      });
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva());

      var primaFinita = false;
      var secondaFinita = false;
      final prima = servizio(c)
          .uscitaPerChiusura(collegato: true)
          .then((_) => primaFinita = true);
      final seconda = servizio(c)
          .uscitaPerChiusura(collegato: true)
          .then((_) => secondaFinita = true);
      while (server.richieste.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(
        primaFinita || secondaFinita,
        isFalse,
        reason: 'la seconda non deve uscire prima della risposta',
      );

      risposta.complete(const Risponde(204, ''));
      await Future.wait([prima, seconda]);

      expect(server.richiesteA(uscita), hasLength(1));
    });
  });

  group('nome del dispositivo (DFE-43)', () {
    test('un nome corto resta com\'è, con gli spazi tolti ai lati', () {
      expect(nomeDispositivoPerServer('  PC-SEDE-01 '), 'PC-SEDE-01');
    });

    test('un nome vuoto è null', () {
      expect(nomeDispositivoPerServer(''), isNull);
      expect(nomeDispositivoPerServer('   '), isNull);
    });

    test('si tronca a 100 code point, non a 100 unità UTF-16', () {
      final nome = '😀' * 150; // ogni emoji sono due unità, un code point
      final troncato = nomeDispositivoPerServer(nome)!;

      expect(troncato.runes.length, 100);
      expect(troncato, '😀' * 100);
    });
  });
}

class _RepositoryChePrecipita implements RepositoryAccesso {
  @override
  Future<Sessione> accedi({
    required String nomeUtente,
    required String password,
    String? nomeDispositivo,
  }) => throw StateError('imprevisto');

  @override
  Future<void> esci(String token, {Duration? timeout}) async {}

  @override
  Future<Sessione> primoAccesso({
    required String nomeUtente,
    required String codice,
    required String password,
    required String confermaPassword,
    String? nomeDispositivo,
  }) => throw StateError('imprevisto');
}
