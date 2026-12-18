import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../dominio/azioni_utenza.dart';
import '../dominio/utenza.dart';
import 'finestra_protetta.dart';

/// Che cosa l'operatore ha scelto nella finestra «Utenza».
enum AzioneScelta { modifica, disattiva, reimposta, riattiva, generaCodice }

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
    }) {
      final ammessa = voce?.consentita ?? false;
      void premi() => Navigator.of(context).pop(scelta);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            principale
                ? FilledButton(
                    onPressed: ammessa ? premi : null,
                    child: Text(etichetta),
                  )
                : OutlinedButton(
                    onPressed: ammessa ? premi : null,
                    child: Text(etichetta),
                  ),
            if (voce?.motivo case final motivo?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  motivo,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      );
    }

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
              _Dato('Cognome e nome', utenza.cognomeNome),
              _Dato('Nome utente', utenza.nomeUtente),
              _Dato('Ruolo', utenza.ruolo.etichetta),
              _Dato('Stato', utenza.descrizioneStato(adesso)),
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

class _Dato extends StatelessWidget {
  const _Dato(this.etichetta, this.valore);

  final String etichetta;
  final String valore;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etichetta,
            style: tema.textTheme.labelMedium?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(valore, style: tema.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
