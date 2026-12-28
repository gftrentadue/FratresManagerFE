import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/interfaccia/testo_date.dart';

void main() {
  test('testoGiorno scrive gg/mm/aaaa', () {
    expect(testoGiorno(Giorno.daApi('1980-02-05')), '05/02/1980');
  });

  group('leggiGiornoScritto', () {
    test('legge gg/mm/aaaa, anche con una cifra e con gli spazi ai lati', () {
      expect(leggiGiornoScritto('05/02/1980'), Giorno.daApi('1980-02-05'));
      expect(leggiGiornoScritto(' 5/2/1980 '), Giorno.daApi('1980-02-05'));
      expect(leggiGiornoScritto('29/02/2028'), Giorno.daApi('2028-02-29'));
    });

    test('il campo vuoto è «nessuna data»', () {
      expect(leggiGiornoScritto(''), isNull);
      expect(leggiGiornoScritto('   '), isNull);
    });

    // Un testo sbagliato non deve mai passare per un campo vuoto.
    for (final testo in [
      '5/2/80',
      '05-02-1980',
      '05021980',
      '1980-02-05',
      '05/02',
      'abc',
    ]) {
      test('«$testo» è scritta male', () {
        expect(
          () => leggiGiornoScritto(testo),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'messaggio',
              messaggioDataScrittaMale,
            ),
          ),
        );
      });
    }

    for (final testo in [
      '30/02/2026',
      '29/02/2027',
      '00/01/2026',
      '1/13/2026',
    ]) {
      test('«$testo» non esiste', () {
        expect(
          () => leggiGiornoScritto(testo),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'messaggio',
              messaggioDataInesistente,
            ),
          ),
        );
      });
    }
  });
}
