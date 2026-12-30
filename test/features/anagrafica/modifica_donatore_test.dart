import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/features/anagrafica/dominio/elenchi.dart';
import 'package:fratres_manager/features/anagrafica/dominio/modifica_donatore.dart';
import 'package:fratres_manager/features/anagrafica/dominio/scheda.dart';

import 'dati_prova.dart';

Scheda _scheda([Map<String, Object?> campi = const {}]) =>
    Scheda.daJson({...schedaJson(), ...campi});

void main() {
  group('soli campi cambiati', () {
    test('uguali: niente; un valore tolto parte come null', () {
      final prima = {'nome': 'Anna', 'telefono': '000 111', 'email': null};

      expect(soloCambiati(prima, prima), isEmpty);
      expect(
        soloCambiati(prima, {
          'nome': 'Anna',
          'telefono': null,
          'email': 'a@example.com',
        }),
        {'telefono': null, 'email': 'a@example.com'},
      );
    });

    test('spazi ai lati e testo vuoto non sono un cambiamento', () {
      final scheda = _scheda({'note': '  Nota  ', 'preferenze_contatto': ''});

      expect(valoriSanitari(scheda)['note'], testoPerApi('Nota'));
      expect(valoriSanitari(scheda)['preferenze_contatto'], testoPerApi('  '));
    });

    test('il codice fiscale si confronta senza spazi e in maiuscolo', () {
      final scheda = _scheda({'codice_fiscale': 'ZZZAAA80A01Z001Z'});

      expect(
        valoriAnagrafica(scheda)['codice_fiscale'],
        codicePerApi('zzz aaa 80a01 z001z'),
      );
    });

    test('tutti i giorni, nessun giorno e vuoto sono la stessa cosa', () {
      for (final maschera in [null, 0, 127]) {
        expect(giorniPerApi(maschera), isNull, reason: '$maschera');
      }
      expect(giorniPerApi(96), 96);
      expect(
        valoriSanitari(_scheda({'giorni_preferiti': 127}))['giorni_preferiti'],
        isNull,
      );
    });

    test('una data scritta male resta il testo, non diventa «vuoto»', () {
      expect(giornoPerApi('5/2/1980'), '1980-02-05');
      expect(giornoPerApi(''), isNull);
      expect(giornoPerApi('5/2/80'), '5/2/80');
    });

    test('un comune scritto senza sceglierlo resta il testo', () {
      const comune = Comune(codiceCatastale: 'X001', nome: 'Comune di Prova');

      expect(comunePerApi(comune, 'Comune di Prova'), 'X001');
      expect(comunePerApi(null, 'Comu'), 'Comu');
      expect(comunePerApi(null, ' '), isNull);
    });

    test('«età fertile» non fa parte di nessuna modifica', () {
      final scheda = _scheda({'sesso': 'F', 'eta_fertile': true});

      for (final valori in [
        valoriAnagrafica(scheda),
        valoriRecapiti(scheda),
        valoriSanitari(scheda),
      ]) {
        expect(valori.keys, isNot(contains('eta_fertile')));
      }
    });
  });

  group('cambia stato', () {
    test('verso non attivo: stato e motivo, anche se il motivo manca', () {
      final scheda = _scheda();

      expect(campiStato(scheda, 'NON_ATTIVO', 'NON_VIENE_PIU'), {
        'stato': 'NON_ATTIVO',
        'motivo_non_attivo': 'NON_VIENE_PIU',
      });
      // Parte la richiesta di sceglierlo, non un invio.
      expect(campiStato(scheda, 'NON_ATTIVO', null), {
        'stato': 'NON_ATTIVO',
        'motivo_non_attivo': null,
      });
      expect(campiStato(scheda, 'ATTIVO', null), isEmpty);
    });

    test('di un non attivo si corregge il motivo, o lo si riattiva', () {
      final scheda = _scheda({
        'stato': 'NON_ATTIVO',
        'motivo_non_attivo': 'NON_VIENE_PIU',
      });

      expect(campiStato(scheda, 'NON_ATTIVO', 'NON_VIENE_PIU'), isEmpty);
      expect(campiStato(scheda, 'NON_ATTIVO', 'OLTRE_70_ANNI'), {
        'motivo_non_attivo': 'OLTRE_70_ANNI',
      });
      expect(campiStato(scheda, 'ATTIVO', 'NON_VIENE_PIU'), {
        'stato': 'ATTIVO',
      });
    });

    test('un non attivo senza motivo può restarlo', () {
      final scheda = _scheda({'stato': 'NON_ATTIVO'});

      expect(campiStato(scheda, 'NON_ATTIVO', null), isEmpty);
    });
  });

  group('codice fiscale di una modifica', () {
    test('un valore salvato e non valido non si controlla', () {
      expect(controllaCodiceModificato('VECCHIO', 'VECCHIO'), isNull);
      expect(controllaCodiceModificato('NUOVO', 'VECCHIO'), isNotNull);
    });

    test('presente: non si toglie; mancante: può restare vuoto', () {
      expect(
        controllaCodiceModificato('', 'ZZZAAA80A01Z001Z'),
        'Il codice fiscale si può correggere ma non togliere.',
      );
      expect(controllaCodiceModificato('', null), isNull);
    });
  });

  test('la scheda era cambiata solo se la versione sale di più di uno', () {
    bool cambiata(int risposta, [Map<String, Object?> campi = const {}]) =>
        schedaCambiata(
          versioneLetta: 3,
          versioneRisposta: risposta,
          campi: campi,
        );

    // Niente da cambiare: il Server risponde con la versione che ha.
    expect(cambiata(3), isFalse);
    expect(cambiata(4), isFalse);
    expect(cambiata(5), isTrue);
    // Tornando attivo il ricalcolo delle benemerenze può alzarla di più.
    expect(cambiata(6, {'stato': 'ATTIVO'}), isFalse);
    expect(cambiata(5, {'stato': 'NON_ATTIVO'}), isTrue);
  });
}
