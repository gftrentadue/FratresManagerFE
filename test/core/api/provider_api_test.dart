import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';

import '../../sessione_prova.dart';
import 'server_finto.dart';

void main() {
  const dispositivo = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';

  ProviderContainer contenitore(ServerFinto server) {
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
    addTearDown(c.dispose);
    return c;
  }

  test(
    'il client usa il dispositivo della postazione e il token in memoria',
    () async {
      final server = ServerFinto([Risponde.json({}), Risponde.json({})]);
      final c = contenitore(server);
      final client = c.read(clientApiProvider);

      await client.chiedi<Object?>('GET', '/utenti', converti: (j) => j);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'abc'));
      await client.chiedi<Object?>('GET', '/utenti', converti: (j) => j);

      expect(server.richieste[0].intestazione('Authorization'), isNull);
      expect(server.richieste[1].intestazione('Authorization'), 'Bearer abc');
      expect(
        server.richieste.map((r) => r.intestazione('X-Dispositivo')),
        everyElement(dispositivo),
      );
    },
  );

  test(
    'un 401 NON_AUTENTICATO toglie il token: l\'app torna al login',
    () async {
      final server = ServerFinto([Risponde.errore(401, 'NON_AUTENTICATO')]);
      final c = contenitore(server);
      c.read(sessioneProvider.notifier).apri(sessioneProva(token: 'abc'));

      await expectLater(
        c
            .read(clientApiProvider)
            .chiedi<Object?>('GET', '/utenti', converti: (j) => j),
        throwsA(isA<ErroreServer>()),
      );

      expect(c.read(tokenSessioneProvider), isNull);
      expect(c.read(sessioneProvider), isNull);
      expect(c.read(motivoFineSessioneProvider), 'Messaggio di prova.');
    },
  );

  test('il servizio di scrittura passa dallo stesso client', () async {
    final server = ServerFinto([
      Risponde.json({'id': 'a', 'versione': 1}),
    ]);
    final c = contenitore(server);
    final servizio = c.read(servizioScritturaProvider);

    await servizio.esegui(
      'POST',
      '/utenti',
      operazione: servizio.nuovaOperazione(),
    );

    expect(server.richieste.single.intestazione('X-Dispositivo'), dispositivo);
    expect(server.richieste.single.intestazione('X-Operazione'), isNotNull);
  });

  test('senza configurazione all\'avvio il provider dice cosa manca', () {
    final c = ProviderContainer(retry: nessunRitento);
    addTearDown(c.dispose);

    expect(() => c.read(configurazioneProvider), throwsA(anything));
  });

  test('un provider che fallisce non si ripete di nascosto', () async {
    var chiamate = 0;
    final fallito = FutureProvider<int>((ref) {
      chiamate++;
      throw const ErroreRete();
    });
    final c = ProviderContainer(retry: nessunRitento);
    addTearDown(c.dispose);
    final sub = c.listen(fallito, (_, _) {});
    addTearDown(sub.close);

    await Future<void>.delayed(const Duration(seconds: 2));

    expect(chiamate, 1);
  });
}
