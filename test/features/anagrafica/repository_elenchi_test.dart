import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/features/anagrafica/dati/repository_elenchi.dart';

import '../../core/api/server_finto.dart';

void main() {
  (RepositoryElenchiApi, ServerFinto) repository(List<Esito> esiti) {
    final server = ServerFinto(esiti);
    final client = ClientApi(
      indirizzo: Uri.parse('http://127.0.0.1:8000/api/v1'),
      idDispositivo: '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73',
      token: () => 'token-di-prova',
      sessioneNonValida: (_, _) {},
      adattatore: server,
    );
    return (RepositoryElenchiApi(client), server);
  }

  void verificaLettura(ServerFinto server, String percorso) {
    final r = server.richieste.single;
    expect(r.metodo, 'GET');
    expect(r.uri.path, '/api/v1$percorso');
    expect(r.intestazione('X-Operazione'), isNull);
    expect(r.intestazione('Authorization'), 'Bearer token-di-prova');
  }

  test(
    'cercaComuni: il testo va nel parametro «cerca», omonimi compresi',
    () async {
      final (repo, server) = repository([
        Risponde.json([
          {'codice_catastale': 'X005', 'nome': 'Castro di Prova'},
          {'codice_catastale': 'X006', 'nome': 'Castro di Prova'},
        ]),
      ]);

      final comuni = await repo.cercaComuni('castro di');

      verificaLettura(server, '/comuni');
      expect(server.richieste.single.uri.queryParameters, {
        'cerca': 'castro di',
      });
      expect(comuni.map((c) => c.codiceCatastale), ['X005', 'X006']);
      expect(comuni.map((c) => c.nome).toSet(), {'Castro di Prova'});
    },
  );

  test('cercaComuni: RICERCA_TROPPO_CORTA arriva a chi ha chiesto', () {
    final (repo, _) = repository([
      Risponde.errore(422, 'RICERCA_TROPPO_CORTA'),
    ]);

    expect(
      repo.cercaComuni('a'),
      throwsA(
        isA<ErroreServer>().having(
          (e) => e.codice,
          'codice',
          'RICERCA_TROPPO_CORTA',
        ),
      ),
    );
  });

  test('motivi: con e senza durata, nell\'ordine del Server', () async {
    final (repo, server) = repository([
      Risponde.json([
        {
          'id': 'm1',
          'descrizione': 'Motivo automatico di prova',
          'categoria': 'SANITARIO',
          'durata_valore': 30,
          'durata_unita': 'GIORNI',
          'automatico': true,
        },
        {
          'id': 'm2',
          'descrizione': 'Motivo senza durata',
          'categoria': 'CATEGORIA_NUOVA',
          'durata_valore': null,
          'durata_unita': null,
          'automatico': false,
        },
      ]),
    ]);

    final motivi = await repo.motivi();

    verificaLettura(server, '/motivi-non-disponibilita');
    expect(motivi.map((m) => m.id), ['m1', 'm2']);
    expect(motivi.first.durataValore, 30);
    expect(motivi.first.durataUnita, 'GIORNI');
    expect(motivi.first.automatico, isTrue);
    expect(motivi.last.durataValore, isNull);
    expect(motivi.last.durataUnita, isNull);
    // Un valore sconosciuto resta com'è: l'elenco non fallisce.
    expect(motivi.last.categoria, 'CATEGORIA_NUOVA');
  });

  test(
    'tipiDonazione: ci sono anche i non attivi e i non conteggiati',
    () async {
      final (repo, server) = repository([
        Risponde.json([
          {
            'id': 't1',
            'codice': 'SANGUE_INTERO',
            'descrizione': 'Sangue intero',
            'attivo': true,
            'conteggiata': true,
          },
          {
            'id': 't2',
            'codice': 'STORICO',
            'descrizione': 'Tipo storico',
            'attivo': false,
            'conteggiata': false,
          },
        ]),
      ]);

      final tipi = await repo.tipiDonazione();

      verificaLettura(server, '/tipi-donazione');
      expect(tipi.map((t) => t.codice), ['SANGUE_INTERO', 'STORICO']);
      expect(tipi.map((t) => t.attivo), [true, false]);
      expect(tipi.map((t) => t.conteggiata), [true, false]);
    },
  );

  test('strutture: ci sono anche quelle non attive', () async {
    final (repo, server) = repository([
      Risponde.json([
        {'id': 's1', 'nome': 'Sede di prova', 'tipo': 'SEDE', 'attivo': true},
        {
          'id': 's2',
          'nome': 'Ospedale chiuso di prova',
          'tipo': 'OSPEDALE',
          'attivo': false,
        },
      ]),
    ]);

    final strutture = await repo.strutture();

    verificaLettura(server, '/strutture');
    expect(strutture.map((s) => s.nome), [
      'Sede di prova',
      'Ospedale chiuso di prova',
    ]);
    expect(strutture.last.tipo, 'OSPEDALE');
    expect(strutture.last.attivo, isFalse);
  });

  test('una voce senza un campo obbligatorio è una risposta non valida', () {
    final (repo, _) = repository([
      Risponde.json([
        {'codice_catastale': 'X001'},
      ]),
    ]);

    expect(repo.cercaComuni('bor'), throwsA(isA<ErroreRispostaNonValida>()));
  });
}
