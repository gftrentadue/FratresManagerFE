import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/invio_scrittura.dart';
import '../api/operazione.dart';
import '../api/provider_api.dart';
import '../api/servizio_scrittura.dart';
import 'chiudi_finestra.dart';
import 'finestra_protetta.dart';
import 'riquadro_messaggio.dart';

/// Conferma di una scrittura, con le conseguenze scritte e la scelta «Procedi
/// comunque» / «Annulla» se il Server risponde `LAVORO_IN_SOSPESO` (DFE-58,
/// DFE-63). La stessa operazione serve per il «Riprova» e per il reinvio.
///
/// Si chiude con ciò che danno [riuscita] o [daControllare] (scrittura fatta,
/// riga cambiata da altri, esito incerto); con `null` se l'operatore annulla.
class FinestraConfermaScrittura<T> extends ConsumerStatefulWidget {
  const FinestraConfermaScrittura({
    super.key,
    required this.titolo,
    required this.conseguenze,
    required this.messaggioModificato,
    required this.invia,
    required this.riuscita,
    required this.daControllare,
    this.conProcediComunque = true,
    this.codiciDiConflitto = const {},
    this.messaggioIncerto = messaggioEsitoIncerto,
  });

  final String titolo;
  final String conseguenze;

  /// Vedi [InvioScrittura.messaggioModificato] e
  /// [InvioScrittura.codiciDiConflitto].
  final String messaggioModificato;
  final Set<String> codiciDiConflitto;

  /// Che cosa dire se si chiude senza sapere se la scrittura è avvenuta.
  final String messaggioIncerto;

  /// `false` per le richieste che non accettano
  /// `conferma_lavoro_in_sospeso`: il 409 resta un errore da leggere.
  final bool conProcediComunque;

  final Future<RispostaScrittura> Function(Operazione operazione, bool conferma)
  invia;
  final T Function(RispostaScrittura risposta) riuscita;
  final T Function(String errore) daControllare;

  @override
  ConsumerState<FinestraConfermaScrittura<T>> createState() =>
      _StatoFinestraConferma<T>();
}

class _StatoFinestraConferma<T>
    extends ConsumerState<FinestraConfermaScrittura<T>> {
  late final InvioScrittura _invio;

  @override
  void initState() {
    super.initState();
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
      messaggioModificato: widget.messaggioModificato,
      codiciDiConflitto: widget.codiciDiConflitto,
    );
  }

  Future<void> _conferma({bool procediComunque = false}) async {
    if (_invio.inCorso) return;
    final invio = _invio.invia(widget.invia, conferma: procediComunque);
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      chiudiFinestra(context, widget.riuscita(risposta));
      return;
    }
    if (_invio.conflitto case final conflitto?) {
      chiudiFinestra(context, widget.daControllare(conflitto));
      return;
    }
    setState(() {});
  }

  /// Chiude la finestra. Se non si sa se la scrittura sia avvenuta, la pagina
  /// rilegge l'elenco e lo dice (DFE-57). Durante l'invio non si chiude.
  void _chiudi() {
    if (_invio.inCorso) return;
    Navigator.of(context).pop(
      _invio.esitoIncerto
          ? widget.daControllare(widget.messaggioIncerto)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final errore = _invio.errore;
    final sospeso = widget.conProcediComunque ? _invio.lavoroInSospeso : null;
    final riepilogo = sospeso?.riepilogo;
    final String testoErrore = switch (errore) {
      null => '',
      _ when _invio.esitoIncerto =>
        '${errore.messaggio} Non so se l\'operazione è stata registrata: '
            '«Riprova» la invia di nuovo senza duplicarla.',
      _ => errore.messaggio,
    };

    return FinestraProtetta(
      child: PopScope(
        canPop: !_invio.operazioneAperta,
        onPopInvokedWithResult: (chiusa, _) {
          if (!chiusa) _chiudi();
        },
        child: AlertDialog(
          scrollable: true,
          title: Text(widget.titolo),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.conseguenze),
                if (errore != null) ...[
                  const SizedBox(height: 16),
                  RiquadroMessaggio(
                    testo: riepilogo == null
                        ? testoErrore
                        : '$testoErrore\n$riepilogo',
                  ),
                ],
                if (_invio.inCorso) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _invio.inCorso ? null : _chiudi,
              child: const Text('Annulla'),
            ),
            if (sospeso != null)
              FilledButton(
                onPressed: _invio.inCorso
                    ? null
                    : () => _conferma(procediComunque: true),
                child: const Text('Procedi comunque'),
              )
            else
              FilledButton(
                onPressed: _invio.inCorso ? null : _conferma,
                child: Text(_invio.esitoIncerto ? 'Riprova' : 'Conferma'),
              ),
          ],
        ),
      ),
    );
  }
}
