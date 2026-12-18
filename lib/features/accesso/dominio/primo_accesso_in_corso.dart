/// Chi ha ricevuto il 409 `PRIMO_ACCESSO_RICHIESTO` e deve scegliere la
/// password (DFE-40).
///
/// Il [codice] sta solo in memoria: mai nel router, su disco o nel log.
final class PrimoAccessoInCorso {
  const PrimoAccessoInCorso({required this.nomeUtente, required this.codice});

  /// Il nome della richiesta che ha ricevuto il 409: non si modifica.
  final String nomeUtente;
  final String codice;

  @override
  String toString() => 'PrimoAccessoInCorso($nomeUtente)';
}
