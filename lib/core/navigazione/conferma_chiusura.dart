import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/scritture_in_corso.dart';
import '../interfaccia/chiudi_finestra.dart';

/// Se una scrittura è in volo, chiede se chiudere o uscire comunque (DFE-42):
/// chiudendo ora l'operatore non saprebbe se è stata registrata. Quando le
/// scritture finiscono la domanda si chiude da sola, come con «Resta»: si
/// resta a vedere l'esito (DFE-71).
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
    builder: (_) => _DomandaScritturaInCorso(scritture, uscita: uscita),
  );
  return risposta ?? false;
}

class _DomandaScritturaInCorso extends StatefulWidget {
  const _DomandaScritturaInCorso(this.scritture, {required this.uscita});

  final ScrittureInCorso scritture;
  final bool uscita;

  @override
  State<_DomandaScritturaInCorso> createState() => _StatoDomanda();
}

class _StatoDomanda extends State<_DomandaScritturaInCorso> {
  @override
  void initState() {
    super.initState();
    // Qui e non prima di `showDialog`: vale anche per una scrittura finita
    // mentre la domanda si stava aprendo.
    unawaited(
      widget.scritture.finite.then((_) {
        if (mounted) chiudiFinestra(context, false);
      }),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('C\'è un\'operazione in corso'),
    content: Text(
      'Se ${widget.uscita ? 'esci' : 'chiudi'} ora non saprai se è stata '
      'registrata: dovrai controllare l\'elenco al prossimo accesso. '
      '${widget.uscita ? 'Uscire' : 'Chiudere'} comunque?',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Resta'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: Text(widget.uscita ? 'Esci comunque' : 'Chiudi comunque'),
      ),
    ],
  );
}
