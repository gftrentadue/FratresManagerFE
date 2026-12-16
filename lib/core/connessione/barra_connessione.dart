import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'servizio_connessione.dart';
import 'stato_connessione.dart';

/// Barra sottile in fondo alla finestra, su ogni schermata (DFE-35): pallino
/// colorato e scritta. Il colore non è l'unica informazione: c'è sempre il testo.
class BarraConnessione extends ConsumerWidget {
  const BarraConnessione({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stato = ref.watch(connessioneProvider);
    final (colore, testo) = switch (stato) {
      InVerifica() => (Colors.amber.shade700, 'Verifica del collegamento…'),
      Collegato() => (Colors.green.shade700, 'Collegato'),
      NonCollegato() => (Colors.red.shade700, 'Non collegato'),
    };
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surfaceContainerHighest,
      child: Semantics(
        container: true,
        label: 'Stato del collegamento: $testo',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Container(
                key: const ValueKey('pallino-connessione'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: colore,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  testo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
