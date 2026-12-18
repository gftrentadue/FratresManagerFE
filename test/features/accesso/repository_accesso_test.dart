import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/features/accesso/dati/repository_accesso.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';

  (RepositoryAccessoApi, ServerFinto) repository(List<Esito> esiti) {
    final server = ServerFinto(esiti);
    final client = ClientApi(
      indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
      idDispositivo: dispositivo,
      token: () => null,
      sessioneNonValida: (_, _) {},
      adattatore: server,
    );
    return (RepositoryAccessoApi(client), server);
  }

  test('il login manda nome utente, password e nome del PC, senza '
      'X-Operazione né Authorization', () async {
    final (repo, server) = repository([Risponde.json(rispostaAccesso())]);

    final sessione = await repo.accedi(
      nomeUtente: 'mario.rossi',
      password: 'Password-di-prova1',
      nomeDispositivo: 'PC-PROVA',
    );

    final r = server.richieste.single;
    expect(r.metodo, 'POST');
    expect(r.uri.path, '/api/v1/accesso');
    expect(r.corpo, {
      'nome_utente': 'mario.rossi',
      'password': 'Password-di-prova1',
      'nome_dispositivo': 'PC-PROVA',
    });
    expect(r.intestazione('X-Dispositivo'), dispositivo);
    expect(r.intestazione('X-Operazione'), isNull);
    expect(r.intestazione('Authorization'), isNull);
    expect(sessione.nomeUtente, 'mario.rossi');
  });

  test('senza nome del PC il campo non c\'è', () async {
    final (repo, server) = repository([Risponde.json(rispostaAccesso())]);

    await repo.accedi(nomeUtente: 'mario.rossi', password: 'x');

    expect(server.richieste.single.corpo, isNot(contains('nome_dispositivo')));
  });

  test('il primo accesso manda codice, password e conferma', () async {
    final (repo, server) = repository([Risponde.json(rispostaAccesso())]);

    await repo.primoAccesso(
      nomeUtente: 'mario.rossi',
      codice: 'Ab3dEf9h',
      password: 'Nuova-pw-1',
      confermaPassword: 'Nuova-pw-1',
      nomeDispositivo: 'PC-PROVA',
    );

    final r = server.richieste.single;
    expect(r.uri.path, '/api/v1/accesso/primo');
    expect(r.corpo, {
      'nome_utente': 'mario.rossi',
      'codice': 'Ab3dEf9h',
      'password': 'Nuova-pw-1',
      'conferma_password': 'Nuova-pw-1',
      'nome_dispositivo': 'PC-PROVA',
    });
    expect(r.intestazione('X-Operazione'), isNull);
  });

  test('l\'uscita usa il token dato, non ha corpo né X-Operazione', () async {
    final (repo, server) = repository([const Risponde(204, '')]);

    await repo.esci('da-uscire');

    final r = server.richieste.single;
    expect(r.uri.path, '/api/v1/accesso/uscita');
    expect(r.corpo, isNull);
    expect(r.intestazione('Authorization'), 'Bearer da-uscire');
    expect(r.intestazione('X-Operazione'), isNull);
  });

  test('un errore del Server esce com\'è, senza la password', () async {
    final (repo, _) = repository([
      Risponde.errore(401, 'CREDENZIALI_NON_VALIDE'),
    ]);

    await expectLater(
      repo.accedi(nomeUtente: 'mario.rossi', password: 'Password-di-prova1'),
      throwsA(
        isA<ErroreServer>()
            .having((e) => e.codice, 'codice', 'CREDENZIALI_NON_VALIDE')
            .having(
              (e) => e.toString(),
              'testo',
              isNot(contains('Password-di-prova1')),
            ),
      ),
    );
  });

  test('un ruolo sconosciuto è una risposta non valida', () async {
    final (repo, _) = repository([
      Risponde.json(rispostaAccesso(ruolo: 'SUPERUTENTE')),
    ]);

    await expectLater(
      repo.accedi(nomeUtente: 'a', password: 'b'),
      throwsA(isA<ErroreRispostaNonValida>()),
    );
  });
}
