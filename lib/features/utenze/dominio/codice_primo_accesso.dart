/// Il codice di primo accesso come lo restituisce
/// `POST /utenti/{id}/codice-primo-accesso` (DFE-59).
///
/// Si legge una volta e non si può rileggere dal Server. Vive solo nella
/// finestra che lo mostra: non va in provider, log, `print` né messaggi.
final class CodicePrimoAccesso {
  const CodicePrimoAccesso(this.valore);

  /// Solleva `TypeError` se la risposta non ha la forma del contratto.
  factory CodicePrimoAccesso.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return CodicePrimoAccesso(dati['codice_primo_accesso']! as String);
  }

  final String valore;

  /// Il testo da copiare: senza spazi.
  String get perLaCopia => valore.replaceAll(RegExp(r'\s'), '');

  /// Mai il valore: un oggetto finito per sbaglio in un log non lo rivela.
  @override
  String toString() => 'CodicePrimoAccesso(***)';
}
