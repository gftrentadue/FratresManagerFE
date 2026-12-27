import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:fratres_manager/features/registro/dominio/filtri_registro.dart';
import 'package:fratres_manager/features/registro/dominio/tabelle_registro.dart';
import 'package:fratres_manager/features/registro/dominio/voce_registro.dart';

import 'dati_prova.dart';

void main() {
  group('voce', () {
    test('si legge con autore e PC', () {
      final voce = VoceRegistro.daJson(voceJson());

      expect(voce.id, 100);
      expect(voce.autore, 'Verdi Anna');
      expect(voce.nomeUtenteAutore, 'anna.verdi');
      expect(voce.pc, 'PC-SEGRETERIA');
      expect(voce.riga, (tabella: 'utente', id: idRigaProva));
    });

    test('accessi ed esportazioni: quasi tutto vuoto', () {
      final voce = VoceRegistro.daJson({
        'id': 1,
        'tabella': null,
        'id_riga': null,
        'operazione': 'ACCESSO',
        'valori_prima': null,
        'valori_dopo': null,
        'versione': null,
        'ora_modifica': null,
        'utente_id': null,
        'dispositivo_id': null,
        'data_ora': '2026-12-20T10:00:00+01:00',
        'autore': null,
        'nome_dispositivo': null,
      });

      expect(voce.autore, isNull);
      expect(voce.pc, isNull);
      expect(voce.riga, isNull);
      expect(campiVoce(voce), isEmpty);
    });

    test('campi: assente, vuoto e testo vuoto si distinguono; i valori '
        'arrivano come sono', () {
      final voce = VoceRegistro.daJson(
        voceJson(
          prima: {'a': null, 'b': '', 'c': 'riservato'},
          dopo: {
            'b': 'anonimizzato',
            'c': true,
            'd': 12,
            'e': {
              'x': [1, 'due'],
            },
          },
        ),
      );

      expect(
        [for (final c in campiVoce(voce)) (c.nome, c.prima, c.dopo)],
        [
          ('a', testoCampoVuoto, testoCampoAssente),
          ('b', testoCampoSenzaCaratteri, 'anonimizzato'),
          ('c', 'riservato', 'true'),
          ('d', testoCampoAssente, '12'),
          ('e', testoCampoAssente, '{"x":[1,"due"]}'),
        ],
      );
    });

    test('il testo della voce non contiene i valori', () {
      final voce = VoceRegistro.daJson(
        voceJson(dopo: {'gruppo_sanguigno': 'valore-da-non-scrivere'}),
      );

      expect(voce.toString(), isNot(contains('valore-da-non-scrivere')));
    });
  });

  group('tabelle', () {
    test('nome italiano, sconosciuta com\'è, assente con «—»', () {
      expect(nomeTabella('dispositivo'), 'PC');
      expect(nomeTabella('utente'), 'Utenza');
      expect(nomeTabella('tabella_nuova'), 'tabella_nuova');
      expect(nomeTabella(null), '—');
    });

    test('mancano quelle tecniche', () {
      for (final t in ['registro_modifiche', 'sessione', 'coda_pc']) {
        expect(tabelleRegistro.keys, isNot(contains(t)));
      }
    });
  });

  group('filtri', () {
    test('dall\'indirizzo servono tabella e riga insieme', () {
      final indirizzo = Uri.parse(
        percorsoRegistroRiga(tabella: 'utente', idRiga: idRigaProva),
      );

      expect(indirizzo.path, percorsoRegistro);
      expect(
        FiltriRegistro.daIndirizzo(indirizzo.queryParameters),
        const FiltriRegistro.riga(tabella: 'utente', id: idRigaProva),
      );
      expect(
        FiltriRegistro.daIndirizzo({'id_riga': idRigaProva}),
        const FiltriRegistro(),
      );
      expect(
        FiltriRegistro.daIndirizzo({'tabella': 'utente'}),
        const FiltriRegistro(),
      );
    });

    test('cambiare tabella toglie il filtro per riga', () {
      const riga = FiltriRegistro.riga(tabella: 'utente', id: idRigaProva);

      expect(riga.conTabella('utente').idRiga, idRigaProva);
      expect(riga.conTabella('dispositivo').idRiga, isNull);
      expect(riga.conTabella(null).idRiga, isNull);
      expect(riga.senzaRiga(), const FiltriRegistro(tabella: 'utente'));
    });

    test('«Al» prima di «Dal»; lo stesso giorno va bene', () {
      final uno = DateTime(2026, 12, 1);
      final due = DateTime(2026, 12, 2);

      expect(FiltriRegistro(dal: due, al: uno).intervalloRovesciato, isTrue);
      expect(FiltriRegistro(dal: uno, al: uno).intervalloRovesciato, isFalse);
      expect(FiltriRegistro(dal: due).intervalloRovesciato, isFalse);
    });
  });
}
