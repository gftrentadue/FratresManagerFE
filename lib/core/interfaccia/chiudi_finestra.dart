import 'package:material_ui/material_ui.dart';

/// Chiude la finestra di [context], restituendo [risultato] a chi l'ha aperta.
///
/// Si usa quando la chiusura non parte da un gesto dell'operatore (un
/// salvataggio che finisce): la finestra può non essere in cima, per esempio
/// sotto «C'è un'operazione in corso», e `pop` chiuderebbe l'altra (DFE-70).
void chiudiFinestra<T>(BuildContext context, T risultato) {
  final percorso = ModalRoute.of(context);
  if (percorso == null || !percorso.isActive) return;
  final navigatore = Navigator.of(context);
  if (percorso.isCurrent) {
    navigatore.pop(risultato);
  } else {
    navigatore.removeRoute(percorso, risultato);
  }
}
