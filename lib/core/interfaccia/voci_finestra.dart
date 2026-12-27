/// Le parti delle finestre che mostrano una riga: un dato con la sua etichetta
/// e il pulsante di un'azione con la ragione sotto.
library;

import 'package:material_ui/material_ui.dart';

import 'azione.dart';

class DatoFinestra extends StatelessWidget {
  const DatoFinestra(this.etichetta, this.valore, {super.key});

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

/// Il pulsante è disattivato se [azione] non è consentita o è `null`; la
/// ragione si scrive sotto, così si legge anche da tastiera.
class PulsanteAzione extends StatelessWidget {
  const PulsanteAzione({
    super.key,
    required this.etichetta,
    required this.azione,
    required this.onPressed,
    this.principale = false,
  });

  final String etichetta;
  final Azione? azione;
  final VoidCallback onPressed;
  final bool principale;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final premi = (azione?.consentita ?? false) ? onPressed : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          principale
              ? FilledButton(onPressed: premi, child: Text(etichetta))
              : OutlinedButton(onPressed: premi, child: Text(etichetta)),
          if (azione?.motivo case final motivo?)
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
}
