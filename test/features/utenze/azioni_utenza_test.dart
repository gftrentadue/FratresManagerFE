import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/features/utenze/dominio/azioni_utenza.dart';

import 'dati_prova.dart';

void main() {
  const idOperatore = 'aaaaaaaa-0000-4000-8000-000000000000';
  final adesso = DateTime.parse('2026-12-18T10:00:00+01:00');

  AzioniUtenza azioni(
    Ruolo operatore, {
    String id = '11111111-0000-4000-8000-000000000001',
    String ruolo = 'LIVELLO_2',
    bool attivo = true,
    bool devImpostare = false,
  }) => azioniConsentite(
    operatore: operatore,
    idOperatore: idOperatore,
    utenza: utenzaProva(
      id: id,
      ruolo: ruolo,
      attivo: attivo,
      devImpostare: devImpostare,
    ),
    adesso: adesso,
  );

  List<bool> sino(AzioniUtenza a) => [
    a.modifica.consentita,
    a.disattiva.consentita,
    a.reimposta.consentita,
    a.riattiva.consentita,
    a.generaCodice.consentita,
  ];

  group('un\'altra utenza, per stato', () {
    for (final operatore in [Ruolo.livello1, Ruolo.amministratoreSistema]) {
      test('$operatore: attiva → modifica, disattiva, reimposta', () {
        final a = azioni(operatore);
        expect(sino(a), [true, true, true, false, false]);
        expect(a.puoCambiareRuolo, isTrue);
        expect(a.nota, isNull);
        expect(a.riattiva.motivo, 'L\'utenza è già attiva.');
        expect(
          a.generaCodice.motivo,
          'Serve solo a chi deve ancora fare il primo accesso.',
        );
      });

      test('$operatore: in attesa del primo accesso → anche genera codice', () {
        final a = azioni(operatore, devImpostare: true);
        expect(sino(a), [true, true, true, false, true]);
      });

      test('$operatore: disattivata → modifica e riattiva', () {
        final a = azioni(operatore, attivo: false);
        expect(sino(a), [true, false, false, true, false]);
        expect(a.disattiva.motivo, 'L\'utenza è disattivata.');
        expect(a.reimposta.motivo, contains('riattivala'));
      });
    }
  });

  group('utenza AMMINISTRATORE_SISTEMA', () {
    test('un LIVELLO_1 non ha nessuna azione, con la nota', () {
      final a = azioni(Ruolo.livello1, ruolo: 'AMMINISTRATORE_SISTEMA');
      expect(sino(a), everyElement(isFalse));
      expect(a.nota, notaRiservataAmministratore);
      expect(a.modifica.motivo, notaRiservataAmministratore);
      expect(a.puoCambiareRuolo, isFalse);
    });

    test('un AMMINISTRATORE_SISTEMA la gestisce come le altre', () {
      final a = azioni(
        Ruolo.amministratoreSistema,
        ruolo: 'AMMINISTRATORE_SISTEMA',
      );
      expect(sino(a), [true, true, true, false, false]);
    });
  });

  group('la propria utenza', () {
    for (final operatore in [Ruolo.livello1, Ruolo.amministratoreSistema]) {
      test('$operatore: solo modifica, ruolo fisso, con la nota', () {
        final a = azioni(operatore, id: idOperatore, ruolo: operatore.codice);
        expect(sino(a), [true, false, false, false, false]);
        expect(a.puoCambiareRuolo, isFalse);
        expect(a.nota, notaSuSeStessi);
        expect(a.disattiva.motivo, notaSuSeStessi);
        expect(a.reimposta.motivo, notaSuSeStessi);
      });
    }
  });

  test('LIVELLO_2 e LIVELLO_3 non hanno nessuna azione né ruoli da dare', () {
    for (final operatore in [Ruolo.livello2, Ruolo.livello3]) {
      expect(sino(azioni(operatore)), everyElement(isFalse));
      expect(puoCreareUtenze(operatore), isFalse);
      expect(ruoliAssegnabili(operatore), isEmpty);
    }
  });

  test(
    'ruoli assegnabili: l\'amministratore solo se opera un amministratore',
    () {
      expect(ruoliAssegnabili(Ruolo.livello1), [
        Ruolo.livello1,
        Ruolo.livello2,
        Ruolo.livello3,
      ]);
      expect(
        ruoliAssegnabili(Ruolo.amministratoreSistema),
        contains(Ruolo.amministratoreSistema),
      );
      expect(puoCreareUtenze(Ruolo.livello1), isTrue);
      expect(puoCreareUtenze(Ruolo.amministratoreSistema), isTrue);
    },
  );
}
