/// Gli elenchi di valori dell'anagrafica (FE-2, P2). I comuni e gli ospedali
/// sono quelli sintetici di `prepara`; motivi e tipi di donazione i dati
/// iniziali del database.
library;

import 'package:flutter_test/flutter_test.dart';

import '../ambiente.dart';

void proveElenchi() {
  group('elenchi di valori', () {
    late PcDiProva admin;

    setUpAll(() async {
      admin = PcDiProva('PC-ELENCHI');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() => admin.chiudi());

    test(
      'comuni: per nome, con gli omonimi e senza badare agli accenti',
      () async {
        final castro = await admin.elenchi.cercaComuni('castro');
        expect(castro.map((c) => c.codiceCatastale), ['X005', 'X006']);
        expect(castro.map((c) => c.nome).toSet(), {'Castro di Prova'});

        final citta = await admin.elenchi.cercaComuni('citta es');
        expect(citta.map((c) => c.nome), ['Città Esempio']);
      },
    );

    test('comuni: una lettera sola è una ricerca troppo corta', () async {
      await erroreDi(admin.elenchi.cercaComuni('c'), 'RICERCA_TROPPO_CORTA');
    });

    test('strutture: la sede e gli ospedali, anche quello chiuso', () async {
      final strutture = {
        for (final s in await admin.elenchi.strutture()) s.nome: s,
      };

      expect(strutture['Sede di prova']?.tipo, 'SEDE');
      expect(strutture['Ospedale di prova']?.tipo, 'OSPEDALE');
      expect(strutture['Ospedale di prova']?.attivo, isTrue);
      expect(strutture['Ospedale chiuso di prova']?.attivo, isFalse);
    });

    test('tipi di donazione: i codici del contratto si leggono', () async {
      final tipi = await admin.elenchi.tipiDonazione();
      final sangue = tipi.singleWhere((t) => t.codice == 'SANGUE_INTERO');

      expect(sangue.attivo, isTrue);
      expect(sangue.conteggiata, isTrue);
      expect(tipi.any((t) => !t.attivo), isTrue);
      expect(tipi.any((t) => !t.conteggiata), isTrue);
    });

    test('motivi: con le due categorie e le durate', () async {
      final motivi = await admin.elenchi.motivi();

      expect(motivi.map((m) => m.categoria).toSet(), {
        'SANITARIO',
        'PERSONALE',
      });
      expect(motivi.where((m) => m.automatico), isNotEmpty);
      // Valore e unità della durata vanno insieme.
      for (final motivo in motivi) {
        expect(motivo.durataValore == null, motivo.durataUnita == null);
      }
    });
  });
}
