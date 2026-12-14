/// Problema nella configurazione o nei dati della postazione.
class ErroreConfigurazione implements Exception {
  const ErroreConfigurazione(this.messaggio);

  /// Testo in italiano da mostrare all'operatore.
  final String messaggio;

  @override
  String toString() => messaggio;
}
