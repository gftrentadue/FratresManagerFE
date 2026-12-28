import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/finestra_conferma.dart';
import '../dati/repository_utenze.dart';
import '../dominio/utenza.dart';
import 'esito_finestra.dart';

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

/// Conferma di disattivazione, reimpostazione e riattivazione (DFE-58).
class FinestraConferma extends ConsumerWidget {
  const FinestraConferma({
    super.key,
    required this.utenza,
    required this.azione,
  });

  final Utenza utenza;
  final AzioneConferma azione;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryUtenzeProvider);
    return FinestraConfermaScrittura<EsitoFinestra>(
      titolo: azione.titolo(utenza),
      conseguenze: azione.conseguenze,
      messaggioModificato: messaggioUtenzaModificata,
      // La riattivazione non ha la conferma del lavoro in sospeso (README).
      conProcediComunque: azione != AzioneConferma.riattiva,
      invia: (operazione, conferma) => switch (azione) {
        AzioneConferma.disattiva => repository.disattiva(
          operazione,
          id: utenza.id,
          versione: utenza.versione,
          confermaLavoroInSospeso: conferma,
        ),
        AzioneConferma.reimposta => repository.reimpostaPassword(
          operazione,
          id: utenza.id,
          versione: utenza.versione,
          confermaLavoroInSospeso: conferma,
        ),
        AzioneConferma.riattiva => repository.riattiva(
          operazione,
          id: utenza.id,
          versione: utenza.versione,
        ),
      },
      riuscita: (risposta) {
        final offerta = switch (azione) {
          AzioneConferma.disattiva => null,
          AzioneConferma.reimposta => MotivoOfferta.reimpostata,
          AzioneConferma.riattiva => MotivoOfferta.riattivata,
        };
        return EsitoFinestra(
          conferma: azione.fatto,
          avviso: risposta.avviso,
          informazione: risposta.richiedeRilettura(utenza.versione)
              ? messaggioUtenzaCambiata
              : null,
          offerta: offerta == null
              ? null
              : OffertaCodice(
                  idUtenza: utenza.id,
                  motivo: offerta,
                  nomeUtente: utenza.nomeUtente,
                ),
        );
      },
      daControllare: (errore) => EsitoFinestra(errore: errore),
    );
  }
}
