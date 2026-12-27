/// Un'azione su una riga di un elenco: ammessa, oppure no con la ragione
/// scritta (DFE-55, DFE-62). Un'azione non ammessa non sparisce dalla
/// schermata.
final class Azione {
  const Azione.consentita() : consentita = true, motivo = null;
  const Azione.negata(String this.motivo) : consentita = false;

  final bool consentita;

  /// Perché non si può, in italiano; `null` se l'azione è ammessa.
  final String? motivo;
}
