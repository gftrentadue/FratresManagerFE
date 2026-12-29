import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/scritture_in_corso.dart';
import '../interfaccia/chiudi_finestra.dart';
import '../interfaccia/finestra_protetta.dart';
import 'modulo_aperto.dart';

/// Da che cosa si sta uscendo.
enum Uscita {
  /// Dalla sola pagina: menu, «Indietro», un collegamento.
  pagina('Lascia la pagina'),

  /// Dal gestionale, con «Esci».
  utente('Esci comunque'),

  /// Dall'app, con la «X».
  app('Chiudi comunque');

  const Uscita(this.etichetta);

  /// Il pulsante che conferma.
  final String etichetta;
}

/// Se la pagina aperta ha dati che si perderebbero, chiede conferma (DFE-81).
///
/// Restituisce `true` se si può procedere. Risponde subito, senza `Future`,
/// quando non c'è niente da chiedere: la navigazione resta immediata. Con un
/// invio in volo dalla pagina non si va; «Esci» e la «X» in quel caso usano
/// invece [confermaSeScritturaInCorso], e non fanno una seconda domanda.
FutureOr<bool> confermaAbbandono({
  required ModuloAperto modulo,
  required BuildContext? contesto,
  required Uscita uscita,
}) {
  final stato = modulo.stato;
  switch (stato) {
    case ModuloPulito():
      return true;
    case ModuloInInvio():
      return uscita != Uscita.pagina;
    case ModuloDaConfermare():
      if (modulo.domandaAperta) return false;
      if (contesto == null || !contesto.mounted) return true;
      return _chiediAbbandono(modulo, stato, contesto, uscita);
  }
}

Future<bool> _chiediAbbandono(
  ModuloAperto modulo,
  ModuloDaConfermare stato,
  BuildContext contesto,
  Uscita uscita,
) async {
  modulo.domandaAperta = true;
  try {
    final risposta = await showDialog<bool>(
      context: contesto,
      barrierDismissible: false,
      // La domanda si chiude da sola se la sessione finisce: vale «Resta».
      builder: (context) => FinestraProtetta(
        child: AlertDialog(
          scrollable: true,
          title: Text(stato.titolo),
          content: Text(stato.testo),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Resta'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(uscita.etichetta),
            ),
          ],
        ),
      ),
    );
    return risposta ?? false;
  } finally {
    modulo.domandaAperta = false;
  }
}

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
