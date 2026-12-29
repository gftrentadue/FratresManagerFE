import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/features/anagrafica/dominio/nuovo_donatore.dart';

void main() {
  test('il codice fiscale perde gli spazi e va in maiuscolo (DFE-83)', () {
    expect(pulisciCodiceFiscale(' zzz aaa 80a01\tz001z '), 'ZZZAAA80A01Z001Z');
  });

  test('il codice fiscale: 16 lettere o cifre, il resto lo dice il Server', () {
    expect(controllaCodiceFiscale(null), 'Scrivi il codice fiscale.');
    expect(controllaCodiceFiscale('   '), 'Scrivi il codice fiscale.');
    const sbagliato = 'Il codice fiscale ha 16 lettere o cifre.';
    expect(controllaCodiceFiscale('ZZZAAA80A01Z001'), sbagliato);
    expect(controllaCodiceFiscale('ZZZAAA80A01Z001ZZ'), sbagliato);
    expect(controllaCodiceFiscale('ZZZAAA80A01Z00-Z'), sbagliato);
    // Il carattere di controllo non si guarda.
    expect(controllaCodiceFiscale('zzz aaa 80a01 z001 a'), isNull);
  });

  test('l\'email è facoltativa e ha la chiocciola', () {
    expect(controllaEmail(''), isNull);
    expect(controllaEmail('a@example.com'), isNull);
    expect(
      controllaEmail('a.example.com'),
      'Nell\'email manca la chiocciola (@).',
    );
  });

  test('solo gli obbligatori: nel corpo non c\'è altro', () {
    final corpo = corpoNuovoDonatore(
      cognome: '  Prova ',
      nome: 'Anna',
      codiceFiscale: 'zzzaaa80a01z001z',
      indirizzo: '   ',
      note: '',
    );

    expect(corpo, {
      'cognome': 'Prova',
      'nome': 'Anna',
      'codice_fiscale': 'ZZZAAA80A01Z001Z',
    });
  });

  test('tutto compilato: i nomi del contratto', () {
    final corpo = corpoNuovoDonatore(
      cognome: 'Prova',
      nome: 'Anna',
      codiceFiscale: 'ZZZAAA80A01Z001Z',
      sesso: 'F',
      dataNascita: Giorno.esistente(1980, 2, 5),
      luogoNascitaCodice: 'X001',
      indirizzo: ' Via di Prova ',
      civico: '7',
      cap: '00000',
      comuneResidenza: 'Borgo di Prova',
      telefono: '000 111',
      telefono2: '000 222',
      email: 'anna@example.com',
      consensoPrivacyIl: Giorno.esistente(2026, 1, 15),
      gruppoSanguigno: '0',
      fattoreRh: '-',
      etaFertile: false,
      giorniPreferiti: 96,
      preferenzeContatto: 'Dopo le 18',
      note: 'Nota di prova',
    );

    expect(corpo, {
      'cognome': 'Prova',
      'nome': 'Anna',
      'codice_fiscale': 'ZZZAAA80A01Z001Z',
      'sesso': 'F',
      'data_nascita': '1980-02-05',
      'luogo_nascita_codice': 'X001',
      'indirizzo': 'Via di Prova',
      'civico': '7',
      'cap': '00000',
      'comune_residenza': 'Borgo di Prova',
      'telefono': '000 111',
      'telefono_2': '000 222',
      'email': 'anna@example.com',
      'consenso_privacy_il': '2026-01-15',
      'gruppo_sanguigno': '0',
      'fattore_rh': '-',
      'eta_fertile': false,
      'giorni_preferiti': 96,
      'preferenze_contatto': 'Dopo le 18',
      'note': 'Nota di prova',
    });
  });

  test('l\'età fertile va solo per le donne', () {
    for (final sesso in [null, 'M']) {
      final corpo = corpoNuovoDonatore(
        cognome: 'Prova',
        nome: 'Anna',
        codiceFiscale: 'ZZZAAA80A01Z001Z',
        sesso: sesso,
        etaFertile: true,
      );
      expect(corpo.containsKey('eta_fertile'), isFalse);
    }
  });

  group('età fertile (DFE-91)', () {
    final oggi = Giorno.esistente(2026, 12, 29)!;

    test('il limite è il 48° compleanno', () {
      expect(
        etaDonna(Giorno.esistente(1978, 12, 30), oggi),
        EtaDonna.sottoIlLimite,
      );
      expect(
        etaDonna(Giorno.esistente(1978, 12, 29), oggi),
        EtaDonna.dalLimiteInSu,
      );
    });

    test('nata il 29 febbraio: i 48 anni si compiono il 29 febbraio', () {
      final nascita = Giorno.esistente(1980, 2, 29);

      expect(
        etaDonna(nascita, Giorno.esistente(2028, 2, 28)!),
        EtaDonna.sottoIlLimite,
      );
      expect(
        etaDonna(nascita, Giorno.esistente(2028, 2, 29)!),
        EtaDonna.dalLimiteInSu,
      );
    });

    test('senza data, o con una data futura, l\'età non si sa', () {
      expect(etaDonna(null, oggi), EtaDonna.senzaData);
      expect(etaDonna(Giorno.esistente(2027, 1, 1), oggi), EtaDonna.senzaData);
    });

    test('solo sotto il limite il «sì» non si invia', () {
      expect(etaFertileDaInviare(true, EtaDonna.sottoIlLimite), isNull);
      expect(etaFertileDaInviare(false, EtaDonna.sottoIlLimite), isFalse);
      for (final eta in [EtaDonna.dalLimiteInSu, EtaDonna.senzaData]) {
        expect(etaFertileDaInviare(true, eta), isTrue);
        expect(etaFertileDaInviare(false, eta), isFalse);
        expect(etaFertileDaInviare(null, eta), isNull);
      }
    });
  });

  test('nessun giorno o tutti i giorni: i preferiti non si inviano', () {
    for (final maschera in [0, 127]) {
      final corpo = corpoNuovoDonatore(
        cognome: 'Prova',
        nome: 'Anna',
        codiceFiscale: 'ZZZAAA80A01Z001Z',
        giorniPreferiti: maschera,
      );
      expect(corpo.containsKey('giorni_preferiti'), isFalse);
    }
  });
}
