import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/features/anagrafica/dati/repository_donatori.dart';

import '../../core/api/server_finto.dart';
import 'dati_prova.dart';

void main() {
  (RepositoryDonatoriApi, ServerFinto) repository(List<Esito> esiti) {
    final server = ServerFinto(esiti);
    final client = ClientApi(
      indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
      idDispositivo: '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73',
      token: () => 'token-di-prova',
      sessioneNonValida: (_, _) {},
      adattatore: server,
    );
    final scrittura = ServizioScrittura(client);
    return (RepositoryDonatoriApi(client, scrittura), server);
  }

  test('cerca: il testo va nel parametro «cerca», com\'è scritto', () async {
    final (repo, server) = repository([
      Risponde.json(risultatiJson([donatoreJson()])),
    ]);

    final risultati = await repo.cerca("d'àlb & + 1");

    final r = server.richieste.single;
    expect(r.metodo, 'GET');
    expect(r.uri.path, '/api/v1/donatori');
    expect(r.uri.queryParameters, {'cerca': "d'àlb & + 1"});
    expect(r.intestazione('X-Operazione'), isNull);
    expect(risultati.risultati.single.cognome, 'Prova');
  });

  test('cerca: una risposta di un\'altra forma non si legge', () {
    final (repo, _) = repository([
      Risponde.json(risultatiJson([donatoreJson(dataNascita: '05/02/1980')])),
    ]);

    expect(repo.cerca('prova'), throwsA(isA<ErroreRispostaNonValida>()));
  });

  test('scheda: l\'identificativo va nel percorso, codificato', () async {
    final (repo, server) = repository([Risponde.json(schedaJson())]);

    final scheda = await repo.scheda('a/b');

    final r = server.richieste.single;
    expect(r.metodo, 'GET');
    expect(r.uri.path, '/api/v1/donatori/a%2Fb');
    expect(r.intestazione('X-Operazione'), isNull);
    expect(scheda.matricola, 12);
  });

  test('scheda: una risposta di un\'altra forma non si legge', () {
    final (repo, _) = repository([
      Risponde.json(schedaJson()..remove('periodi')),
    ]);

    expect(repo.scheda('a'), throwsA(isA<ErroreRispostaNonValida>()));
  });

  test('crea: corpo com\'è, con operazione e ora, senza versione', () async {
    final (repo, server) = repository([
      Risponde.json({
        'id': idDonatore(40),
        'versione': 1,
        'matricola': 40,
      }, stato: 201),
    ]);
    final operazione = ServizioScrittura(
      ClientApi(
        indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
        idDispositivo: '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73',
        token: () => null,
        sessioneNonValida: (_, _) {},
      ),
    ).nuovaOperazione();

    final risposta = await repo.crea(operazione, {'cognome': 'Prova'});

    final r = server.richieste.single;
    expect(r.metodo, 'POST');
    expect(r.uri.path, '/api/v1/donatori');
    expect(r.intestazione('X-Operazione'), operazione.id);
    final corpo = r.corpo! as Map<String, Object?>;
    expect(corpo.keys.toSet(), {'cognome', 'ora_modifica'});
    expect(risposta.id, idDonatore(40));
    expect(risposta.dati['matricola'], 40);
  });

  test('modifica: PATCH con la versione letta, e i null restano', () async {
    final (repo, server) = repository([
      Risponde.json({'id': idDonatore(40), 'versione': 4}),
    ]);
    final operazione = ServizioScrittura(
      ClientApi(
        indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
        idDispositivo: '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73',
        token: () => null,
        sessioneNonValida: (_, _) {},
      ),
    ).nuovaOperazione();

    final risposta = await repo.modifica(
      operazione,
      id: 'a/b',
      versione: 3,
      campi: {'telefono': null},
    );

    final r = server.richieste.single;
    expect(r.metodo, 'PATCH');
    expect(r.uri.path, '/api/v1/donatori/a%2Fb');
    expect(r.intestazione('X-Operazione'), operazione.id);
    final corpo = r.corpo! as Map<String, Object?>;
    expect(corpo.keys.toSet(), {'telefono', 'versione', 'ora_modifica'});
    expect(corpo['telefono'], isNull);
    expect(corpo['versione'], 3);
    expect(risposta.versione, 4);
  });
}
