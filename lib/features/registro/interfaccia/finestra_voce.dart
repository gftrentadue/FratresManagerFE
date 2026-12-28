import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../../core/interfaccia/voci_finestra.dart';
import '../dominio/operazioni_registro.dart';
import '../dominio/tabelle_registro.dart';
import '../dominio/voce_registro.dart';

const notaConflitto =
    'Conflitto: «Prima» è il valore salvato da un altro operatore, che questa '
    'modifica ha sovrascritto.';

/// Il dettaglio di una voce (DFE-66). Restituisce `true` se si chiede
/// «Modifiche di questa riga».
///
/// I valori possono essere dati sanitari: la finestra si chiude con la
/// sessione.
class FinestraVoce extends StatelessWidget {
  const FinestraVoce({super.key, required this.voce});

  final VoceRegistro voce;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final campi = campiVoce(voce);
    final autore = voce.autore;
    final modifica = voce.oraModifica;

    return FinestraProtetta(
      child: AlertDialog(
        scrollable: true,
        title: const Text('Voce del registro'),
        content: SizedBox(
          width: 720,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DatoFinestra('Operazione', nomeOperazione(voce.operazione)),
              DatoFinestra(
                'Autore',
                autore == null ? '—' : '$autore (${voce.nomeUtenteAutore})',
              ),
              DatoFinestra('PC', voce.pc ?? '—'),
              DatoFinestra('Ora del Server', testoDataOraSecondi(voce.dataOra)),
              DatoFinestra(
                'Ora della modifica sulla postazione',
                modifica == null ? '—' : testoDataOraSecondi(modifica),
              ),
              DatoFinestra('Tabella', nomeTabella(voce.tabella)),
              DatoFinestra('Riga', voce.idRiga ?? '—'),
              DatoFinestra('Versione', voce.versione?.toString() ?? '—'),
              if (voce.operazione == operazioneConflitto) ...[
                const SizedBox(height: 4),
                Text(notaConflitto, style: tema.textTheme.bodyMedium),
              ],
              const SizedBox(height: 12),
              if (campi.isEmpty)
                const Text('Questa voce non ha valori.')
              else ...[
                _Riga(const [
                  'Campo',
                  'Prima',
                  'Dopo',
                ], stile: tema.textTheme.labelLarge),
                const Divider(height: 1),
                for (final campo in campi) ...[
                  _Riga([
                    campo.nome,
                    campo.prima,
                    campo.dopo,
                  ], stile: tema.textTheme.bodyMedium),
                  const Divider(height: 1),
                ],
              ],
            ],
          ),
        ),
        actions: [
          if (voce.riga != null)
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Modifiche di questa riga'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }
}

class _Riga extends StatelessWidget {
  const _Riga(this.celle, {required this.stile});

  final List<String> celle;
  final TextStyle? stile;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < celle.length; i++)
          Expanded(
            flex: i == 0 ? 2 : 3,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(celle[i], style: stile),
            ),
          ),
      ],
    ),
  );
}
