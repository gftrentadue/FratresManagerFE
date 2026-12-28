/// Stato del Server, accesso e dimensione del testo (P6, P7, P8).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/connessione/servizio_connessione.dart';
import 'package:fratres_manager/core/connessione/stato_connessione.dart';
import 'package:fratres_manager/core/scala/servizio_scala.dart';

import '../ambiente.dart';

void proveAccesso() {
  group('stato e accesso', () {
    late PcDiProva pc;
    setUpAll(() => pc = PcDiProva('PC-ACCESSO'));
    tearDownAll(() => pc.chiudi());

    test('il Server risponde e il client risulta collegato', () async {
      final fine = DateTime.now().add(const Duration(seconds: 10));
      while (pc.contenitore.read(connessioneProvider) is InVerifica &&
          DateTime.now().isBefore(fine)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }

      expect(pc.contenitore.read(connessioneProvider), const Collegato());
    });

    test('primo accesso dell\'amministratore di sistema', () async {
      final sessione = await pc.primoAccesso(
        nomeAmministratore,
        codiceAmministratore,
      );

      expect(sessione.ruolo, Ruolo.amministratoreSistema);
      expect(sessione.scalaTesto, 100);
    });

    test('uscita: il token di prima non vale più', () async {
      final token = pc.sessione!.token;

      await pc.accesso.esci();

      expect(pc.sessione, isNull);
      await erroreDi(
        pc.client.chiedi(
          'GET',
          '/utenti',
          tokenEsplicito: token,
          converti: (json) => json,
        ),
        'NON_AUTENTICATO',
      );
    });

    test('password errata e utente inesistente: stesso codice', () async {
      for (final (nome, password) in [
        (nomeAmministratore, 'Sbagliata-di-prova1'),
        ('nessuno.${sigla()}', passwordDiProva),
      ]) {
        await pc.accesso.accedi(nomeUtente: nome, password: password);

        expect(pc.sessione, isNull);
        expect(pc.codiceErroreAccesso, 'CREDENZIALI_NON_VALIDE');
      }
    });

    test('la dimensione del testo si salva sull\'utenza, anche all\'uscita '
        '(DFE-46)', () async {
      await pc.entra(nomeAmministratore);
      final scala = pc.contenitore.read(servizioScalaProvider.notifier);
      scala.passo(1);
      // Subito: il salvataggio in attesa parte prima dell'uscita.
      await pc.accesso.esci();
      expect(pc.contenitore.read(scalaTestoProvider), 100);

      expect((await pc.entra(nomeAmministratore)).scalaTesto, 115);

      scala.ripristina();
      await pc.accesso.esci();
      expect((await pc.entra(nomeAmministratore)).scalaTesto, 100);
      await pc.accesso.esci();
    });
  });
}
