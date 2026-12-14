import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/configurazione/ambiente_windows.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/errore_configurazione.dart';

void main() {
  late Directory cartella;
  late AmbienteWindows ambiente;

  setUp(() {
    cartella = Directory.systemTemp.createTempSync('fratres_config_');
    ambiente = AmbienteWindows(cartella, nomeComputer: 'PC-PROVA');
  });

  tearDown(() => cartella.deleteSync(recursive: true));

  File file() => File(ambiente.percorso(nomeFileConfigurazione));

  void scriviIndirizzo(String indirizzo) =>
      file().writeAsStringSync(jsonEncode({'indirizzo_api': indirizzo}));

  String leggi({bool debug = false}) =>
      leggiConfigurazione(ambiente, debug: debug).indirizzoApi.toString();

  Matcher erroreCon(String testo) => throwsA(
    isA<ErroreConfigurazione>().having(
      (e) => e.messaggio,
      'messaggio',
      allOf(contains(testo), contains(file().path)),
    ),
  );

  group('file assente', () {
    test('in debug vale l\'indirizzo di sviluppo', () {
      expect(leggi(debug: true), 'http://127.0.0.1:8000/api/v1');
    });

    test('fuori dal debug è un errore che dice cosa scrivere', () {
      expect(leggi, erroreCon('indirizzo_api'));
    });
  });

  group('file sbagliato', () {
    final casi = {
      'non è JSON': '{indirizzo_api:',
      'è vuoto': '',
      'non è un oggetto': '["https://server/api/v1"]',
      'non ha l\'indirizzo': '{"altro": 1}',
      'ha un indirizzo che non è un testo': '{"indirizzo_api": 8000}',
    };

    for (final MapEntry(key: caso, value: contenuto) in casi.entries) {
      for (final debug in [true, false]) {
        test('$caso (debug: $debug)', () {
          file().writeAsStringSync(contenuto);

          expect(() => leggi(debug: debug), erroreCon('indirizzo_api'));
        });
      }
    }

    test('non è in UTF-8', () {
      file().writeAsBytesSync([0xFF, 0xFE, 0x7B, 0x00]);

      expect(leggi, erroreCon('Non riesco a leggere'));
    });
  });

  group('indirizzo accettato', () {
    final casi = [
      'https://192.168.1.3/api/v1',
      'https://server.fratres.test:8443/api/v1',
      'http://127.0.0.1:8000/api/v1',
      'http://localhost:8000/api/v1',
      'http://[::1]:8000/api/v1',
    ];

    for (final indirizzo in casi) {
      test(indirizzo, () {
        scriviIndirizzo(indirizzo);

        expect(leggi(), indirizzo);
      });
    }

    test('la / finale si toglie', () {
      scriviIndirizzo('https://192.168.1.3/api/v1/');

      expect(leggi(), 'https://192.168.1.3/api/v1');
    });

    test('le chiavi in più si ignorano', () {
      file().writeAsStringSync(
        '{"indirizzo_api": "https://server/api/v1", "nota": "prova"}',
      );

      expect(leggi(), 'https://server/api/v1');
    });

    test('il file può iniziare con il BOM', () {
      file().writeAsBytesSync([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode('{"indirizzo_api": "https://server/api/v1"}'),
      ]);

      expect(leggi(), 'https://server/api/v1');
    });
  });

  group('indirizzo rifiutato', () {
    final casi = {
      'https://192.168.1.3': 'deve finire con /api/v1',
      'https://192.168.1.3/api/v2': 'deve finire con /api/v1',
      'https://192.168.1.3/api/v1//': 'deve finire con /api/v1',
      'https://192.168.1.3/api/v1?x=1': 'deve finire con /api/v1',
      'http://192.168.1.3/api/v1': 'serve https://',
      'http://localhost.fratres.test/api/v1': 'serve https://',
      '192.168.1.3/api/v1': 'non è valido',
      'localhost:8000/api/v1': 'non è valido',
      'ftp://server/api/v1': 'non è valido',
      'https:///api/v1': 'non è valido',
      '': 'non è valido',
    };

    for (final MapEntry(key: indirizzo, value: motivo) in casi.entries) {
      test('«$indirizzo»', () {
        scriviIndirizzo(indirizzo);

        expect(leggi, erroreCon(motivo));
      });
    }
  });
}
