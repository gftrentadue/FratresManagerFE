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

  test('un scala_testo rimasto nel file si ignora (DFE-45)', () {
    prepara(
      '{"id_dispositivo": "$id", "nome_computer": "PC-PROVA", '
      '"scala_testo": 130}',
    );

    final postazione = archivio().carica();

    // Il PC non conserva la scala: il campo non conta e non si rilegge.
    expect(postazione.idDispositivo, id);
    expect(postazione.nomeComputer, 'PC-PROVA');
  });

  test('un PC rinominato aggiorna il nome e toglie la scala vecchia', () {
    prepara(
      '{"id_dispositivo": "$id", "nome_computer": "VECCHIO", '
      '"scala_testo": 115}',
    );

    final postazione = archivio('NUOVO').carica();

    expect(postazione.nomeComputer, 'NUOVO');
    expect(salvato(), {'id_dispositivo': id, 'nome_computer': 'NUOVO'});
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
