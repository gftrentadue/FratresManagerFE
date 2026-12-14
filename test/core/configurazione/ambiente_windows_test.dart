/// Prove di `AmbienteWindows`: confrontano percorsi con la `\`, quindi hanno
/// senso solo su Windows.
@TestOn('windows')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/configurazione/ambiente_windows.dart';
import 'package:fratres_manager/core/configurazione/errore_configurazione.dart';

void main() {
  test('i file stanno in LOCALAPPDATA\\FratresManager', () {
    final ambiente = AmbienteWindows.daSistema(
      variabili: {'LOCALAPPDATA': r'C:\Prova\Local'},
    );

    expect(
      ambiente.percorso('config.json'),
      r'C:\Prova\Local\FratresManager\config.json',
    );
    expect(ambiente.nomeComputer, Platform.localHostname);
  });

  test('senza LOCALAPPDATA è un errore', () {
    expect(
      () => AmbienteWindows.daSistema(variabili: {}),
      throwsA(isA<ErroreConfigurazione>()),
    );
  });

  test('una scrittura che non riesce è un errore con il percorso', () {
    final temporanea = Directory.systemTemp.createTempSync('fratres_scrivi_');
    addTearDown(() => temporanea.deleteSync(recursive: true));
    final occupato = File('${temporanea.path}${Platform.pathSeparator}file')
      ..writeAsStringSync('');
    // La cartella non si può creare: al suo posto c'è un file.
    final ambiente = AmbienteWindows(
      Directory(occupato.path),
      nomeComputer: 'PC-PROVA',
    );

    expect(
      () => ambiente.scrivi('postazione.json', '{}'),
      throwsA(
        isA<ErroreConfigurazione>().having(
          (e) => e.messaggio,
          'messaggio',
          contains('postazione.json'),
        ),
      ),
    );
  });
}
