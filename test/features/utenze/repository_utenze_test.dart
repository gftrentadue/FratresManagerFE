import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/features/utenze/dati/repository_utenze.dart';

import '../../core/api/server_finto.dart';
import 'dati_prova.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';
  const id = '11111111-0000-4000-8000-000000000001';
  final ora = DateTime.parse('2026-12-18T10:00:00+01:00');

  (RepositoryUtenzeApi, ServerFinto, ServizioScrittura) repository(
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
    return (RepositoryUtenzeApi(client, scrittura), server, scrittura);
  }

  test(
    'elenca: GET /utenti, nell\'ordine del Server, senza X-Operazione',
    () async {
      final (repo, server, _) = repository([
        Risponde.json([
          utenzaJson(cognome: 'Alfa'),
          utenzaJson(cognome: 'Beta'),
        ]),
      ]);

      final elenco = await repo.elenca();

      final r = server.richieste.single;
      expect(r.metodo, 'GET');
      expect(r.uri.path, '/api/v1/utenti');
      expect(r.intestazione('X-Operazione'), isNull);
      expect(r.intestazione('Authorization'), 'Bearer token-di-prova');
      expect(elenco.map((u) => u.cognome), ['Alfa', 'Beta']);
    },
  );

  test('un elenco con un ruolo sconosciuto è una risposta non valida', () {
    final (repo, _, _) = repository([
      Risponde.json([utenzaJson(ruolo: 'SUPER')]),
    ]);
    expect(repo.elenca(), throwsA(isA<ErroreRispostaNonValida>()));
  });

  test(
    'crea: POST /utenti con nome, cognome, ruolo, X-Operazione e ora',
    () async {
      final (repo, server, scrittura) = repository([
        Risponde.json(
          rispostaScritturaProva(versione: 1, altro: {'nome_utente': 'a.b'}),
          stato: 201,
        ),
      ]);
      final operazione = scrittura.nuovaOperazione();

      final risposta = await repo.crea(
        operazione,
        nome: 'Anna',
        cognome: 'Bruni',
        ruolo: Ruolo.livello3,
      );

      final r = server.richieste.single;
      expect(r.metodo, 'POST');
      expect(r.uri.path, '/api/v1/utenti');
      expect(r.intestazione('X-Operazione'), operazione.id);
      expect(r.corpo, {
        'nome': 'Anna',
        'cognome': 'Bruni',
        'ruolo': 'LIVELLO_3',
        'ora_modifica': formattaDataOra(ora),
      });
      expect(risposta.dati['nome_utente'], 'a.b');
    },
  );

  test('modifica: PATCH con la versione e solo i campi cambiati', () async {
    final (repo, server, scrittura) = repository([
      Risponde.json(rispostaScritturaProva()),
    ]);

    await repo.modifica(
      scrittura.nuovaOperazione(),
      id: id,
      versione: 3,
      cognome: 'Verdi',
    );

    final r = server.richieste.single;
    expect(r.metodo, 'PATCH');
    expect(r.uri.path, '/api/v1/utenti/$id');
    expect(r.corpo, {
      'cognome': 'Verdi',
      'ora_modifica': formattaDataOra(ora),
      'versione': 3,
    });
  });

  test('disattivazione e reimpostazione: versione e conferma del lavoro in sospeso', () async {
    final (repo, server, scrittura) = repository([
      Risponde.json(rispostaScritturaProva()),
      Risponde.json(rispostaScritturaProva()),
    ]);
    final operazione = scrittura.nuovaOperazione();

    await repo.disattiva(operazione, id: id, versione: 3);
    await repo.reimpostaPassword(
      operazione,
      id: id,
      versione: 3,
      confermaLavoroInSospeso: true,
    );

    expect(server.richieste[0].uri.path, '/api/v1/utenti/$id/disattivazione');
    expect(
      server.richieste[0].corpo,
      containsPair('conferma_lavoro_in_sospeso', false),
    );
    expect(server.richieste[0].corpo, containsPair('versione', 3));
    expect(
      server.richieste[1].uri.path,
      '/api/v1/utenti/$id/reimpostazione-password',
    );
    expect(
      server.richieste[1].corpo,
      containsPair('conferma_lavoro_in_sospeso', true),
    );
    // Stessa operazione: il Server applica una volta sola.
    expect(server.richieste[1].intestazione('X-Operazione'), operazione.id);
  });

  test('riattivazione: solo la versione', () async {
    final (repo, server, scrittura) = repository([
      Risponde.json(rispostaScritturaProva()),
    ]);

    await repo.riattiva(scrittura.nuovaOperazione(), id: id, versione: 3);

    final r = server.richieste.single;
    expect(r.uri.path, '/api/v1/utenti/$id/riattivazione');
    expect(r.corpo, {'ora_modifica': formattaDataOra(ora), 'versione': 3});
  });

  test(
    'il codice: nessuna X-Operazione, nessun corpo, nessun ritento',
    () async {
      final (repo, server, _) = repository([
        Risponde.json({'codice_primo_accesso': 'Ab3dEf9h'}),
        Fallisce.connessione(),
      ]);

      final codice = await repo.generaCodice(id);
      expect(codice.valore, 'Ab3dEf9h');
      final r = server.richieste.single;
      expect(r.metodo, 'POST');
      expect(r.uri.path, '/api/v1/utenti/$id/codice-primo-accesso');
      expect(r.intestazione('X-Operazione'), isNull);
      expect(r.corpo, isNull);

      // Rete caduta: una sola richiesta, nessun ritento.
      await expectLater(repo.generaCodice(id), throwsA(isA<ErroreRete>()));
      expect(server.richieste, hasLength(2));
    },
  );

  test(
    'le scritture ritentano con la stessa operazione se cade la rete',
    () async {
      final (repo, server, scrittura) = repository([
        Fallisce.connessione(),
        Risponde.json(rispostaScritturaProva()),
      ]);
      final operazione = scrittura.nuovaOperazione();

      await repo.riattiva(operazione, id: id, versione: 3);

      expect(server.richieste, hasLength(2));
      expect(
        server.richieste.map((r) => r.intestazione('X-Operazione')).toSet(),
        {operazione.id},
      );
    },
  );
}
