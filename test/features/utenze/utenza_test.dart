import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/features/utenze/dominio/codice_primo_accesso.dart';
import 'package:fratres_manager/features/utenze/dominio/utenza.dart';

import 'dati_prova.dart';

void main() {
  final adesso = DateTime.parse('2026-12-18T10:00:00+01:00');

  group('Utenza.daJson', () {
    test('legge tutti i campi del contratto', () {
      final u = Utenza.daJson(
        utenzaJson(bloccatoFinoA: '2026-12-18T12:30:00+01:00', versione: 7),
      );

      expect(u.id, '11111111-0000-4000-8000-000000000001');
      expect(u.cognomeNome, 'Bianchi Giulia');
      expect(u.nomeUtente, 'giulia.bianchi');
      expect(u.ruolo, Ruolo.livello2);
      expect(u.attivo, isTrue);
      expect(u.deveImpostarePassword, isFalse);
      expect(
        u.bloccatoFino!.isAtSameMomentAs(
          DateTime.parse('2026-12-18T12:30:00+01:00'),
        ),
        isTrue,
      );
      expect(u.versione, 7);
    });

    test('bloccato_fino_a assente vale nessun blocco', () {
      expect(Utenza.daJson(utenzaJson()).bloccatoFino, isNull);
    });

    test('un ruolo sconosciuto o un campo mancante non si accettano', () {
      expect(
        () => Utenza.daJson(utenzaJson(ruolo: 'SUPER')),
        throwsFormatException,
      );
      expect(
        () => Utenza.daJson({...utenzaJson()}..remove('versione')),
        throwsA(isA<TypeError>()),
      );
    });

    test('l\'elenco si legge nell\'ordine del Server', () {
      final elenco = Utenza.elencoDaJson([
        utenzaJson(cognome: 'Alfa'),
        utenzaJson(cognome: 'Beta'),
      ]);
      expect(elenco.map((u) => u.cognome), ['Alfa', 'Beta']);
    });
  });

  group('stato (DFE-54)', () {
    test('attiva', () {
      final u = utenzaProva();
      expect(u.stato(adesso), StatoUtenza.attiva);
      expect(u.descrizioneStato(adesso), 'Attiva');
    });

    test('disattivata, anche se aveva un blocco o il primo accesso', () {
      final u = utenzaProva(
        attivo: false,
        devImpostare: true,
        bloccatoFinoA: '2026-12-19T10:00:00+01:00',
      );
      expect(u.stato(adesso), StatoUtenza.disattivata);
      expect(u.descrizioneStato(adesso), 'Disattivata');
    });

    test('in attesa del primo accesso', () {
      final u = utenzaProva(devImpostare: true);
      expect(u.stato(adesso), StatoUtenza.inAttesaPrimoAccesso);
      expect(u.descrizioneStato(adesso), 'In attesa del primo accesso');
    });

    test('bloccata solo se il blocco è nel futuro, con ora e data', () {
      final blocco = DateTime.parse('2026-12-18T12:05:00+01:00');
      final u = utenzaProva(bloccatoFinoA: '2026-12-18T12:05:00+01:00');
      final locale = blocco.toLocal();
      String due(int n) => n.toString().padLeft(2, '0');

      expect(u.stato(adesso), StatoUtenza.bloccata);
      expect(
        u.descrizioneStato(adesso),
        'Bloccata fino alle ${due(locale.hour)}:${due(locale.minute)} del '
        '${due(locale.day)}/${due(locale.month)}/${locale.year}',
      );
      // Il blocco è finito: torna attiva.
      expect(
        u.stato(DateTime.parse('2026-12-18T12:05:01+01:00')),
        StatoUtenza.attiva,
      );
    });
  });

  group('controllaNomeUtenza (DFE-56)', () {
    test('accetta un nome con spazi ai lati e lettere accentate', () {
      expect(controllaNomeUtenza('  Niccolò ', campo: 'nome'), isNull);
      expect(controllaNomeUtenza('De Luca', campo: 'cognome'), isNull);
    });

    test('rifiuta vuoto, solo spazi e solo segni', () {
      expect(controllaNomeUtenza(null, campo: 'nome'), 'Scrivi il nome.');
      expect(controllaNomeUtenza('   ', campo: 'nome'), 'Scrivi il nome.');
      expect(
        controllaNomeUtenza('--', campo: 'cognome'),
        'Il cognome deve contenere almeno una lettera o una cifra.',
      );
    });

    test('accetta 100 caratteri e rifiuta 101', () {
      expect(controllaNomeUtenza('a' * 100, campo: 'nome'), isNull);
      expect(
        controllaNomeUtenza('a' * 101, campo: 'nome'),
        'Il nome può avere al massimo 100 caratteri.',
      );
    });
  });

  test('il codice di primo accesso: copia senza spazi, mai nel testo', () {
    final codice = CodicePrimoAccesso.daJson({
      'codice_primo_accesso': 'Ab3d Ef9h',
    });

    expect(codice.valore, 'Ab3d Ef9h');
    expect(codice.perLaCopia, 'Ab3dEf9h');
    expect('$codice', isNot(contains('Ab3d')));
  });
}
