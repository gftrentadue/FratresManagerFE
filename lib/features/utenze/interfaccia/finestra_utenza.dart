import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/voci_finestra.dart';
import '../dominio/azioni_utenza.dart';
import '../dominio/utenza.dart';

/// Che cosa l'operatore ha scelto nella finestra «Utenza».
enum AzioneScelta {
  modifica,
  disattiva,
  reimposta,
  riattiva,
  generaCodice,
  registro,
}

/// La finestra «Utenza» (DFE-54, DFE-55): i dati della riga e le azioni.
/// Un'azione non ammessa resta, disattivata, con la ragione scritta sotto.
class FinestraUtenza extends ConsumerWidget {
  const FinestraUtenza({super.key, required this.utenza});

  final Utenza utenza;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessione = ref.watch(sessioneProvider);
    final adesso = DateTime.now();
    final azioni = sessione == null
        ? null
        : azioniConsentite(
            operatore: sessione.ruolo,
            idOperatore: sessione.id,
            utenza: utenza,
            adesso: adesso,
          );
    final tema = Theme.of(context);

    Widget azione(
      String etichetta,
      Azione? voce,
      AzioneScelta scelta, {
      bool principale = false,
    }) => PulsanteAzione(
      etichetta: etichetta,
      azione: voce,
      principale: principale,
      onPressed: () => Navigator.of(context).pop(scelta),
    );

    return FinestraProtetta(
      child: AlertDialog(
        scrollable: true,
        title: const Text('Utenza'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DatoFinestra('Cognome e nome', utenza.cognomeNome),
              DatoFinestra('Nome utente', utenza.nomeUtente),
              DatoFinestra('Ruolo', utenza.ruolo.etichetta),
              DatoFinestra('Stato', utenza.descrizioneStato(adesso)),
              if (azioni?.nota case final nota?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(nota, style: tema.textTheme.bodyMedium),
                ),
              const SizedBox(height: 16),
              azione(
                'Modifica',
                azioni?.modifica,
                AzioneScelta.modifica,
                principale: true,
              ),
              azione('Disattiva', azioni?.disattiva, AzioneScelta.disattiva),
              azione(
                'Reimposta password',
                azioni?.reimposta,
                AzioneScelta.reimposta,
              ),
              azione('Riattiva', azioni?.riattiva, AzioneScelta.riattiva),
              azione(
                'Genera codice',
                azioni?.generaCodice,
                AzioneScelta.generaCodice,
              ),
              // È una lettura: c'è anche dove le azioni non sono ammesse.
              azione(
                'Modifiche nel registro',
                const Azione.consentita(),
                AzioneScelta.registro,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }
}
