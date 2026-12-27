import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/features/dispositivi/dati/repository_dispositivi.dart';

import '../../core/api/server_finto.dart';
import 'dati_prova.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';
  const id = '22222222-0000-4000-8000-000000000001';
  final ora = DateTime.parse('2026-12-27T10:00:00+01:00');

  (RepositoryDispositiviApi, ServerFinto, ServizioScrittura) repository(
    List<Esito> esiti,
  ) {
    final server = ServerFinto(esiti);
    final client = ClientApi(
      indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
      idDispositivo: dispositivo,
      token: () => 'token-di-prova',
      sessioneNonValida: (_, _) {},
      adattatore: server,
    );
    final scrittura = ServizioScrittura(
      client,
      orologio: () => ora,
      attendi: (_) async {},
    );
    return (RepositoryDispositiviApi(client, scrittura), server, scrittura);
  }

  Esito riuscita() => Risponde.json({'id': id, 'versione': 4});

  test('elenca: GET /dispositivi senza X-Operazione', () async {
    final (repo, server, _) = repository([
      Risponde.json([pcJson(nome: 'PC-A'), pcJson(nome: 'PC-B')]),
    ]);

    final elenco = await repo.elenca();

    final r = server.richieste.single;
    expect(r.metodo, 'GET');
    expect(r.uri.path, '/api/v1/dispositivi');
    expect(r.intestazione('X-Operazione'), isNull);
    expect(elenco.map((pc) => pc.nome), ['PC-A', 'PC-B']);
  });

  test('un elenco di forma diversa è una risposta non valida', () {
    final (repo, _, _) = repository([
      Risponde.json([
        {'id': id},
      ]),
    ]);
    expect(repo.elenca(), throwsA(isA<ErroreRispostaNonValida>()));
  });

  test('rinomina: PATCH con il solo nome', () async {
    final (repo, server, scrittura) = repository([riuscita()]);
    final operazione = scrittura.nuovaOperazione();

    await repo.rinomina(operazione, id: id, versione: 3, nome: 'PC-NUOVO');

    final r = server.richieste.single;
    expect(r.metodo, 'PATCH');
    expect(r.uri.path, '/api/v1/dispositivi/$id');
    expect(r.intestazione('X-Operazione'), operazione.id);
    expect(r.corpo, {
      'nome': 'PC-NUOVO',
      'ora_modifica': formattaDataOra(ora),
      'versione': 3,
    });
  });

  test('metti «sede»: solo il segno, senza conferma', () async {
    final (repo, server, scrittura) = repository([riuscita()]);

    await repo.impostaSede(
      scrittura.nuovaOperazione(),
      id: id,
      versione: 3,
      sede: true,
    );

    expect(server.richieste.single.corpo, {
      'sede': true,
      'ora_modifica': formattaDataOra(ora),
      'versione': 3,
    });
  });

  test('togli «sede»: il segno e la conferma del lavoro in sospeso', () async {
    final (repo, server, scrittura) = repository([riuscita()]);

    await repo.impostaSede(
      scrittura.nuovaOperazione(),
      id: id,
      versione: 3,
      sede: false,
      confermaLavoroInSospeso: true,
    );

    expect(server.richieste.single.corpo, {
      'sede': false,
      'conferma_lavoro_in_sospeso': true,
      'ora_modifica': formattaDataOra(ora),
      'versione': 3,
    });
  });

  test('revoca: POST con la conferma', () async {
    final (repo, server, scrittura) = repository([riuscita()]);

    await repo.revoca(scrittura.nuovaOperazione(), id: id, versione: 3);

    final r = server.richieste.single;
    expect(r.metodo, 'POST');
    expect(r.uri.path, '/api/v1/dispositivi/$id/revoca');
    expect(r.corpo, {
      'conferma_lavoro_in_sospeso': false,
      'ora_modifica': formattaDataOra(ora),
      'versione': 3,
    });
  });

  test('revoca confermata: conferma_lavoro_in_sospeso vero', () async {
    final (repo, server, scrittura) = repository([riuscita()]);

    await repo.revoca(
      scrittura.nuovaOperazione(),
      id: id,
      versione: 3,
      confermaLavoroInSospeso: true,
    );

    expect(
      server.richieste.single.corpo,
      containsPair('conferma_lavoro_in_sospeso', true),
    );
  });

  test('riammetti: solo versione e ora (un campo in più è un 422)', () async {
    final (repo, server, scrittura) = repository([riuscita()]);

    await repo.riammetti(scrittura.nuovaOperazione(), id: id, versione: 3);

    final r = server.richieste.single;
    expect(r.uri.path, '/api/v1/dispositivi/$id/riammissione');
    expect(r.corpo, {'ora_modifica': formattaDataOra(ora), 'versione': 3});
  });
}
