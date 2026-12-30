import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/provider_api.dart';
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

  /// Il pulsante che conferma quando si perde qualcosa.
  final String etichetta;
}

/// La domanda da mettere a schermo.
typedef _Domanda = ({String titolo, String? testo, String conferma});

/// Prima di uscire si chiede conferma: con «Esci» e la «X» sempre (DFE-93),
/// lasciando la sola pagina solo se ci sono dati che si perderebbero (DFE-81).
/// Dove si perde qualcosa la domanda lo dice, ed è l'unica.
///
/// Restituisce `true` se si può procedere. Risponde subito, senza `Future`,
/// quando non c'è niente da chiedere: la navigazione resta immediata. Con un
/// invio in volo dalla pagina non si va; «Esci» e la «X» in quel caso usano
/// invece [confermaSeScritturaInCorso], e non fanno una seconda domanda. Con
/// una domanda già a schermo risponde di no.
FutureOr<bool> confermaAbbandono({
  required ModuloAperto modulo,
  required BuildContext? contesto,
  required Uscita uscita,
}) {
  final _Domanda domanda;
  switch (modulo.stato) {
    case ModuloInInvio():
      return uscita != Uscita.pagina;
    case ModuloDaConfermare(:final titolo, :final testo):
      domanda = (titolo: titolo, testo: testo, conferma: uscita.etichetta);
    case ModuloPulito():
      switch (uscita) {
        case Uscita.pagina:
          return true;
        case Uscita.utente:
          domanda = (
            titolo: 'Uscire dal gestionale?',
            testo: null,
            conferma: 'Esci',
          );
        case Uscita.app:
          domanda = (
            titolo: 'Chiudere Fratres Manager?',
            testo: null,
            conferma: 'Chiudi',
          );
      }
  }
  if (modulo.domandaAperta) return false;
  if (contesto == null || !contesto.mounted) return true;
  return _chiedi(modulo, domanda, contesto);
}

Future<bool> _chiedi(
  ModuloAperto modulo,
  _Domanda domanda,
  BuildContext contesto,
) async {
  modulo.domandaAperta = true;
  try {
    // Senza sessione (accesso, primo accesso) la domanda non si protegge: la
    // finestra protetta si toglierebbe da sola e la «X» non chiuderebbe mai.
    final conSessione =
        ProviderScope.containerOf(
          contesto,
          listen: false,
        ).read(sessioneProvider) !=
        null;
    final risposta = await showDialog<bool>(
      context: contesto,
      barrierDismissible: false,
      builder: (context) {
        final finestra = AlertDialog(
          scrollable: true,
          title: Text(domanda.titolo),
          content: domanda.testo == null ? null : Text(domanda.testo!),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Resta'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(domanda.conferma),
            ),
          ],
        );
        // La domanda si chiude da sola se la sessione finisce: vale «Resta».
        return conSessione ? FinestraProtetta(child: finestra) : finestra;
      },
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
/// finestra dove chiedere, o risposta affermativa. Con una domanda già a
/// schermo risponde di no.
Future<bool> confermaSeScritturaInCorso({
  required ScrittureInCorso scritture,
  required ModuloAperto modulo,
  required BuildContext? contesto,
  required bool uscita,
}) async {
  if (!scritture.ciSono || contesto == null || !contesto.mounted) return true;
  if (modulo.domandaAperta) return false;
  modulo.domandaAperta = true;
  try {
    final risposta = await showDialog<bool>(
      context: contesto,
      barrierDismissible: false,
      builder: (_) => _DomandaScritturaInCorso(scritture, uscita: uscita),
    );
    return risposta ?? false;
  } finally {
    modulo.domandaAperta = false;
  }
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
