import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/interfaccia/testo_date.dart';
import 'package:fratres_manager/features/dispositivi/dominio/pc.dart';

import 'dati_prova.dart';

void main() {
  group('Pc.daJson', () {
    test('legge tutti i campi e compone «Annotato da»', () {
      final pc = Pc.daJson(pcJson(sede: true));

      expect(pc.nome, 'PC-SALA');
      expect(pc.sede, isTrue);
      expect(pc.annotatoDa, 'Rossi Mario (mario.rossi)');
      expect(pc.versione, 3);
      expect(pc.revocato, isFalse);
      expect(pc.descrizioneSede, 'Sì');
      expect(pc.descrizioneStato, 'Attivo');
    });

    test('i campi che possono mancare', () {
      final pc = Pc.daJson(pcJson(registratoDa: null, ultimoUso: null));

      expect(pc.annotatoDa, isNull);
      expect(pc.ultimoUso, isNull);
      expect(pc.descrizioneUltimoUso, 'Mai');
      expect(pc.descrizioneSede, 'No');
    });

    test('un PC revocato lo dice con la data', () {
      const quando = '2026-12-10T12:00:00+01:00';
      final pc = pcProva(revocatoIl: quando);

      expect(pc.revocato, isTrue);
      expect(
        pc.descrizioneStato,
        'Revocato il ${testoData(DateTime.parse(quando).toLocal())}',
      );
    });

    test('un campo mancante è un errore di forma', () {
      final senzaNome = pcJson()..remove('nome');
      expect(() => Pc.daJson(senzaNome), throwsA(isA<TypeError>()));
    });

    test('date nel formato gg/mm/aaaa e 24 ore', () {
      expect(testoData(DateTime(2026, 3, 5)), '05/03/2026');
      expect(testoDataOra(DateTime(2026, 3, 5, 7, 4)), '05/03/2026 07:04');
    });
  });

  test('«questo PC» si riconosce senza badare a maiuscole', () {
    final pc = pcProva();
    expect(pc.eIlPc(pc.id.toUpperCase()), isTrue);
    expect(pc.eIlPc('22222222-0000-4000-8000-000000000099'), isFalse);
  });

  group('azioniPc (DFE-62)', () {
    test('un PC attivo: «sede» e revoca ammesse', () {
      final azioni = azioniPc(pcProva(), inUso: false);
      expect(azioni.cambiaSede.consentita, isTrue);
      expect(azioni.revoca.consentita, isTrue);
    });

    test('il PC in uso non si revoca, ma la «sede» si cambia', () {
      final azioni = azioniPc(pcProva(sede: true), inUso: true);
      expect(azioni.cambiaSede.consentita, isTrue);
      expect(azioni.revoca.consentita, isFalse);
      expect(azioni.revoca.motivo, notaPcInUso);
    });

    test('a un PC revocato non si mette «sede»', () {
      final azioni = azioniPc(
        pcProva(revocatoIl: '2026-12-10T12:00:00+01:00'),
        inUso: false,
      );
      expect(azioni.cambiaSede.consentita, isFalse);
      expect(azioni.cambiaSede.motivo, notaPcRevocato);
    });
  });

  group('controllaNomePc', () {
    test('vuoto o di soli spazi', () {
      expect(controllaNomePc(''), 'Scrivi il nome del PC.');
      expect(controllaNomePc('   '), 'Scrivi il nome del PC.');
      expect(controllaNomePc(null), 'Scrivi il nome del PC.');
    });

    test('fino a 100 caratteri, spazi ai lati non contati', () {
      expect(controllaNomePc(' ${'a' * 100} '), isNull);
      expect(controllaNomePc('a' * 101), isNotNull);
    });

    test('non serve una lettera o una cifra: il Server non lo chiede', () {
      expect(controllaNomePc('---'), isNull);
    });
  });
}
