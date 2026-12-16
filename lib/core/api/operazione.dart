/// Un'operazione di scrittura, fissata nel momento in cui l'operatore agisce
/// (DFE-25).
///
/// Chi la crea la conserva finché la scrittura non riesce o l'operatore
/// rinuncia: il «Riprova» e il reinvio per `LAVORO_IN_SOSPESO` usano la stessa
/// operazione, così il Server applica la scrittura una volta sola.
class Operazione {
  const Operazione({required this.id, required this.oraModifica});

  /// UUID dell'intestazione `X-Operazione`.
  final String id;

  /// Il momento dell'azione dell'operatore, non quello del tentativo.
  final DateTime oraModifica;
}

/// Un orologio sostituibile nei test.
typedef Orologio = DateTime Function();
