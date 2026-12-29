import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../interfaccia/data_di_oggi.dart';
import '../tema/colori.dart';
import 'servizio_connessione.dart';
import 'stato_connessione.dart';

/// Barra sottile in fondo alla finestra, su ogni schermata (DFE-35): pallino
/// colorato e scritta. Il colore non è l'unica informazione: c'è sempre il testo.
///
/// Accanto c'è la data di oggi (DFE-90). A destra c'è uno spazio per [finale]
/// (DFE-49: il selettore della scala).
class BarraConnessione extends ConsumerWidget {
  const BarraConnessione({super.key, this.finale});

  /// Sta a destra, allineato al bordo; può andare a capo se non ci sta.
  final Widget? finale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stato = ref.watch(connessioneProvider);
    final (colore, testo) = switch (stato) {
      InVerifica() => (coloreInVerifica, 'Verifica del collegamento…'),
      Collegato() => (coloreCollegato, 'Collegato'),
      NonCollegato() => (coloreNonCollegato, 'Non collegato'),
    };
    final tema = Theme.of(context);
    return Material(
      color: tema.colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            // Solo l'indicatore è un'unica voce per i lettori di schermo: il
            // selettore a destra ha le sue.
            Semantics(
              container: true,
              label: 'Stato del collegamento: $testo',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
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
                  Text(
                    testo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            // Nelle finestre strette [finale] va a capo sotto la data.
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                children: [const DataDiOggi(), ?finale],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
