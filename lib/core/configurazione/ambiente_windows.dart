import 'dart:io';

import 'ambiente_postazione.dart';
import 'errore_configurazione.dart';

/// I file stanno in `%LOCALAPPDATA%\FratresManager\` (DFE-8): per utente di
/// Windows, ma non nel profilo che segue l'utente da un PC all'altro.
class AmbienteWindows implements AmbientePostazione {
  AmbienteWindows(this.cartella, {required this.nomeComputer});

  /// [variabili] sostituisce le variabili d'ambiente nei test.
  factory AmbienteWindows.daSistema({Map<String, String>? variabili}) {
    final base = (variabili ?? Platform.environment)['LOCALAPPDATA'];
    if (base == null || base.isEmpty) {
      throw const ErroreConfigurazione(
        'Windows non indica la cartella dei dati dell\'utente '
        '(variabile LOCALAPPDATA).',
      );
    }
    return AmbienteWindows(
      Directory('$base${Platform.pathSeparator}FratresManager'),
      nomeComputer: Platform.localHostname,
    );
  }

  final Directory cartella;

  @override
  final String nomeComputer;

  @override
  String percorso(String nomeFile) =>
      '${cartella.path}${Platform.pathSeparator}$nomeFile';

  @override
  String? leggi(String nomeFile) {
    final file = File(percorso(nomeFile));
    try {
      return file.readAsStringSync();
    } on PathNotFoundException {
      return null;
    } on FileSystemException {
      throw ErroreConfigurazione('Non riesco a leggere il file ${file.path}.');
    }
  }

  @override
  void scrivi(String nomeFile, String contenuto) {
    final destinazione = File(percorso(nomeFile));
    try {
      cartella.createSync(recursive: true);
      // Prima in un file temporaneo: la rinomina sostituisce quello vero solo
      // quando il contenuto è completo.
      File('${destinazione.path}.tmp')
        ..writeAsStringSync(contenuto, flush: true)
        ..renameSync(destinazione.path);
    } on FileSystemException {
      throw ErroreConfigurazione(
        'Non riesco a salvare il file ${destinazione.path}.',
      );
    }
  }
}
