import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/features/anagrafica/dominio/ricerca.dart';

import 'dati_prova.dart';

void main() {
  test('bastaPerCercare: una cifra, oppure 2 tra lettere e cifre', () {
    for (final testo in ['1', ' 7 ', '333 12', 'ro', 'Nì', 'a1', "d'a"]) {
      expect(bastaPerCercare(testo), isTrue, reason: testo);
    }
    // Spazi, apostrofi e punteggiatura non contano.
    for (final testo in ['', '   ', 'r', " d' ", 'a.', '--']) {
      expect(bastaPerCercare(testo), isFalse, reason: testo);
    }
  });

  test('lo stato si scrive in italiano, un valore nuovo resta com\'è', () {
    expect(testoStatoDonatore('ATTIVO'), 'Attivo');
    expect(testoStatoDonatore('SOSPESO'), 'Sospeso');
    expect(testoStatoDonatore('NON_ATTIVO'), 'Non attivo');
    expect(testoStatoDonatore('ALTRO'), 'ALTRO');
  });

  test('una riga si legge, anche con i campi vuoti', () {
    final risultati = RisultatiRicerca.daJson(
      risultatiJson([
        donatoreJson(segno65: true, matricolaUnita: 3),
        donatoreJson(matricola: 13, dataNascita: null, telefono: null),
      ], altri: true),
    );

    expect(risultati.altri, isTrue);
    final [prima, seconda] = risultati.risultati;
    expect(prima.id, idDonatore(12));
    expect(prima.cognomeNome, 'Prova Anna');
    expect(prima.dataNascita, Giorno.daApi('1980-02-05'));
    expect(prima.segno65Anni, isTrue);
    expect(prima.matricolaUnita, 3);
    expect(seconda.dataNascita, isNull);
    expect(seconda.dataNascitaMancante, isTrue);
    expect(seconda.telefono, isNull);
    expect(seconda.matricolaUnita, isNull);
  });
}
