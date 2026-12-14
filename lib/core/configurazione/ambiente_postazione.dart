/// Ciò che dipende dal sistema operativo: i file della postazione e il nome
/// del PC (DFE-19). Oggi esiste solo la realizzazione per Windows.
abstract interface class AmbientePostazione {
  String get nomeComputer;

  /// Percorso completo del file, da mostrare nei messaggi.
  String percorso(String nomeFile);

  /// Contenuto del file, oppure `null` se il file non c'è.
  ///
  /// Un file che c'è ma non si legge è un `ErroreConfigurazione`.
  String? leggi(String nomeFile);

  /// Scrive il file senza lasciarlo a metà se la scrittura si interrompe.
  void scrivi(String nomeFile, String contenuto);
}
