/// Quante scritture sono partite e non hanno ancora una risposta (DFE-42).
///
/// Serve a chiedere conferma prima di chiudere l'app o di uscire: con una
/// scrittura in volo l'operatore non saprebbe se è stata registrata.
class ScrittureInCorso {
  int _conteggio = 0;

  bool get ciSono => _conteggio > 0;

  /// Esegue [azione] e, finché dura, la conta come scrittura in corso.
  Future<T> segui<T>(Future<T> Function() azione) async {
    _conteggio++;
    try {
      return await azione();
    } finally {
      _conteggio--;
    }
  }
}
