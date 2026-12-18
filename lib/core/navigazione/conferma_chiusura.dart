import 'package:material_ui/material_ui.dart';

import '../api/scritture_in_corso.dart';

/// Se una scrittura è in volo, chiede se chiudere o uscire comunque (DFE-42):
/// chiudendo ora l'operatore non saprebbe se è stata registrata.
///
/// Restituisce `true` se si può procedere: nessuna scrittura in corso, nessuna
/// finestra dove chiedere, o risposta affermativa.
Future<bool> confermaSeScritturaInCorso({
  required ScrittureInCorso scritture,
  required BuildContext? contesto,
  required bool uscita,
}) async {
  if (!scritture.ciSono || contesto == null || !contesto.mounted) return true;
  final risposta = await showDialog<bool>(
    context: contesto,
    barrierDismissible: false,
    builder: (contesto) => AlertDialog(
      scrollable: true,
      title: const Text('C\'è un\'operazione in corso'),
      content: Text(
        'Se ${uscita ? 'esci' : 'chiudi'} ora non saprai se è stata '
        'registrata: dovrai controllare l\'elenco al prossimo accesso. '
        '${uscita ? 'Uscire' : 'Chiudere'} comunque?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(contesto).pop(false),
          child: const Text('Resta'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(contesto).pop(true),
          child: Text(uscita ? 'Esci comunque' : 'Chiudi comunque'),
        ),
      ],
    ),
  );
  return risposta ?? false;
}
