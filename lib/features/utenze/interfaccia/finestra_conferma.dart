import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../dati/invio_scrittura.dart';
import '../dati/repository_utenze.dart';
import '../dominio/utenza.dart';
import 'esito_finestra.dart';
import 'finestra_protetta.dart';

/// Le tre azioni che chiedono conferma con le conseguenze scritte (DFE-58).
enum AzioneConferma {
  disattiva,
  reimposta,
  riattiva;

  String titolo(Utenza utenza) => switch (this) {
    disattiva => 'Disattivare l\'utenza di ${utenza.nome} ${utenza.cognome}?',
    reimposta => 'Reimpostare la password di ${utenza.nome} ${utenza.cognome}?',
    riattiva => 'Riattivare l\'utenza di ${utenza.nome} ${utenza.cognome}?',
  };

  String get conseguenze => switch (this) {
    disattiva =>
      'L\'utente esce subito dal gestionale e non può più accedere. '
          'Si riattiva quando serve.',
    reimposta =>
      'La password attuale non vale più e le sessioni dell\'utente si '
          'chiudono. Serve un nuovo codice di primo accesso.',
    riattiva =>
      'L\'utenza torna al primo accesso: la password di prima non vale più '
          'e serve un nuovo codice.',
  };

  String get fatto => switch (this) {
    disattiva => 'Utenza disattivata.',
    reimposta => 'Password reimpostata.',
    riattiva => 'Utenza riattivata.',
  };
}

/// Conferma di disattivazione, reimpostazione e riattivazione, con la scelta
/// «Procedi comunque» / «Annulla» se il Server risponde `LAVORO_IN_SOSPESO`
/// (DFE-58). La stessa operazione serve per il «Riprova» e per il reinvio.
class FinestraConferma extends ConsumerStatefulWidget {
  const FinestraConferma({
    super.key,
    required this.utenza,
    required this.azione,
  });

  final Utenza utenza;
  final AzioneConferma azione;

  @override
  ConsumerState<FinestraConferma> createState() => _StatoFinestraConferma();
}

class _StatoFinestraConferma extends ConsumerState<FinestraConferma> {
  late final InvioScrittura _invio;

  @override
  void initState() {
    super.initState();
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
    );
  }

  Future<void> _conferma({bool procediComunque = false}) async {
    if (_invio.inCorso) return;
    final repository = ref.read(repositoryUtenzeProvider);
    final utenza = widget.utenza;
    final invio = _invio.invia((operazione, conferma) {
      switch (widget.azione) {
        case AzioneConferma.disattiva:
          return repository.disattiva(
            operazione,
            id: utenza.id,
            versione: utenza.versione,
            confermaLavoroInSospeso: conferma,
          );
        case AzioneConferma.reimposta:
          return repository.reimpostaPassword(
            operazione,
            id: utenza.id,
            versione: utenza.versione,
            confermaLavoroInSospeso: conferma,
          );
        case AzioneConferma.riattiva:
          return repository.riattiva(
            operazione,
            id: utenza.id,
            versione: utenza.versione,
          );
      }
    }, conferma: procediComunque);
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      final offerta = switch (widget.azione) {
        AzioneConferma.disattiva => null,
        AzioneConferma.reimposta => MotivoOfferta.reimpostata,
        AzioneConferma.riattiva => MotivoOfferta.riattivata,
      };
      Navigator.of(context).pop(
        EsitoFinestra(
          conferma: widget.azione.fatto,
          avviso: risposta.avviso,
          errore: risposta.richiedeRilettura(utenza.versione)
              ? messaggioUtenzaModificata
              : null,
          offerta: offerta == null
              ? null
              : OffertaCodice(
                  idUtenza: utenza.id,
                  motivo: offerta,
                  nomeUtente: utenza.nomeUtente,
                ),
        ),
      );
      return;
    }
    if (_invio.conflitto case final conflitto?) {
      Navigator.of(context).pop(EsitoFinestra(errore: conflitto));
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
          ? const EsitoFinestra(errore: messaggioEsitoIncerto)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final errore = _invio.errore;
    // La riattivazione non ha la conferma del lavoro in sospeso (README):
    // se il Server la chiedesse comunque, resta un errore da leggere.
    final sospeso = widget.azione == AzioneConferma.riattiva
        ? null
        : _invio.lavoroInSospeso;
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
          title: Text(widget.azione.titolo(widget.utenza)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.azione.conseguenze),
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
