import 'package:fratres_manager/core/configurazione/ambiente_postazione.dart';

/// File della postazione in memoria: le prove non toccano `%LOCALAPPDATA%`.
class AmbienteFinto implements AmbientePostazione {
  AmbienteFinto({
    this.nomeComputer = 'PC-PROVA',
    Map<String, String> file = const {},
  }) : file = {...file};

  @override
  final String nomeComputer;

  final Map<String, String> file;

  @override
  String percorso(String nomeFile) => 'finto/$nomeFile';

  @override
  String? leggi(String nomeFile) => file[nomeFile];

  @override
  void scrivi(String nomeFile, String contenuto) => file[nomeFile] = contenuto;
}
