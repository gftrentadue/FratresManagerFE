import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/configurazione/ambiente_windows.dart';
import 'package:fratres_manager/core/configurazione/errore_configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';

void main() {
  const id = '3f8a1c2e-5b7d-4e9a-8c10-2d6f4a9b1e73';

  late Directory temporanea;
  late Directory cartella;

  setUp(() {
    temporanea = Directory.systemTemp.createTempSync('fratres_postazione_');
    // Non esiste ancora, come al primo avvio.
    cartella = Directory(
      '${temporanea.path}${Platform.pathSeparator}FratresManager',
    );
  });

  tearDown(() => temporanea.deleteSync(recursive: true));

  AmbienteWindows ambiente([String nomeComputer = 'PC-PROVA']) =>
      AmbienteWindows(cartella, nomeComputer: nomeComputer);

  ArchivioPostazione archivio([String nomeComputer = 'PC-PROVA']) =>
      ArchivioPostazione(ambiente(nomeComputer));

  File file() => File(ambiente().percorso(nomeFilePostazione));

  void prepara(String contenuto) {
    cartella.createSync();
    file().writeAsStringSync(contenuto);
  }

  Object? salvato() => jsonDecode(file().readAsStringSync());

  test('al primo avvio genera un UUID e lo conserva', () {
    final prima = archivio().carica();
    final dopo = archivio().carica();

    expect(
      prima.idDispositivo,
      matches(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      ),
    );
    expect(dopo.idDispositivo, prima.idDispositivo);
    expect(prima.nomeComputer, 'PC-PROVA');
    expect(prima.scalaScelta, isNull);
    expect(prima.scalaTesto, 100);
    expect(salvato(), {
      'id_dispositivo': prima.idDispositivo,
      'nome_computer': 'PC-PROVA',
    });
  });

  test('due installazioni hanno UUID diversi', () {
    final primo = archivio().carica().idDispositivo;
    file().deleteSync();

    expect(archivio().carica().idDispositivo, isNot(primo));
  });

  test('la scala scelta si ritrova al riavvio', () {
    final salvata = archivio().salvaScala(archivio().carica(), 130);
    final riletta = archivio().carica();

    expect(salvata.scalaTesto, 130);
    expect(riletta.scalaScelta, 130);
    expect(riletta.idDispositivo, salvata.idDispositivo);
    expect(cartella.listSync(), hasLength(1), reason: 'nessun temporaneo');
  });

  test('un livello di scala non previsto non si salva', () {
    final postazione = archivio().carica();

    expect(() => archivio().salvaScala(postazione, 200), throwsArgumentError);
    expect(archivio().carica().scalaScelta, isNull);
  });

  for (final scala in ['90', '"130"', '130.0', 'null']) {
    test('una scala non valida nel file ($scala) vale 100', () {
      prepara('{"id_dispositivo": "$id", "scala_testo": $scala}');

      final postazione = archivio().carica();

      expect(postazione.idDispositivo, id);
      expect(postazione.scalaTesto, 100);
    });
  }

  test('un PC rinominato aggiorna il nome e conserva il resto', () {
    prepara(
      '{"id_dispositivo": "$id", "nome_computer": "VECCHIO", '
      '"scala_testo": 115}',
    );

    final postazione = archivio('NUOVO').carica();

    expect(postazione.nomeComputer, 'NUOVO');
    expect(salvato(), {
      'id_dispositivo': id,
      'nome_computer': 'NUOVO',
      'scala_testo': 115,
    });
  });

  final danneggiati = {
    'non è JSON': '{"id_dispositivo": ',
    'è vuoto': '',
    'non è un oggetto': '"$id"',
    'non ha l\'UUID': '{"scala_testo": 115}',
    'ha un UUID non valido': '{"id_dispositivo": "abc"}',
  };

  for (final MapEntry(key: caso, value: contenuto) in danneggiati.entries) {
    test('un file che $caso non si riscrive', () {
      prepara(contenuto);

      expect(
        () => archivio().carica(),
        throwsA(
          isA<ErroreConfigurazione>().having(
            (e) => e.messaggio,
            'messaggio',
            allOf(contains(file().path), contains('danneggiato')),
          ),
        ),
      );
      expect(file().readAsStringSync(), contenuto);
    });
  }

  test('un file illeggibile non si rigenera', () {
    // Una cartella al posto del file: c'è qualcosa, ma non si legge.
    Directory(file().path).createSync(recursive: true);

    expect(() => archivio().carica(), throwsA(isA<ErroreConfigurazione>()));
    expect(Directory(file().path).existsSync(), isTrue);
  });
}
