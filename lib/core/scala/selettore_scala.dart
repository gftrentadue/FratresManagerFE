import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'livelli_scala.dart';
import 'servizio_scala.dart';

/// Il selettore della scala per chi usa il mouse (DFE-49): **A−**, «Testo
/// N %», **A+**, e a sinistra l'avviso se il salvataggio non è riuscito
/// (DFE-46). Sta nella barra in fondo, che è fuori da ogni `Overlay`: per
/// questo ci sono solo pulsanti semplici, senza menu a tendina né tooltip.
class SelettoreScala extends ConsumerStatefulWidget {
  const SelettoreScala({super.key});

  @override
  ConsumerState<SelettoreScala> createState() => _StatoSelettoreScala();
}

class _StatoSelettoreScala extends ConsumerState<SelettoreScala> {
  final _focusRiduci = FocusNode(debugLabel: 'scala-riduci');
  final _focusIngrandisci = FocusNode(debugLabel: 'scala-ingrandisci');

  @override
  void dispose() {
    _focusRiduci.dispose();
    _focusIngrandisci.dispose();
    super.dispose();
  }

  /// Un passo con il pulsante. Se il passo porta a un estremo, il pulsante
  /// premuto si spegne: il focus passa prima all'altro, perché chi usa Tab e
  /// Invio non resti senza focus (DFE-49).
  void _passo(int direzione) {
    final stato = ref.read(servizioScalaProvider);
    final nuovo = livelloVicino(stato.scala, direzione);
    if (nuovo != null && livelloVicino(nuovo, direzione) == null) {
      (direzione > 0 ? _focusRiduci : _focusIngrandisci).requestFocus();
    }
    ref.read(servizioScalaProvider.notifier).passo(direzione);
  }

  @override
  Widget build(BuildContext context) {
    final stato = ref.watch(servizioScalaProvider);
    final tema = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (stato.nonSalvata)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                avvisoScalaNonSalvata,
                key: const ValueKey('avviso-scala-non-salvata'),
                textAlign: TextAlign.end,
                style: tema.textTheme.labelMedium?.copyWith(
                  color: tema.colorScheme.error,
                ),
              ),
            ),
          ),
        IconButton(
          key: const ValueKey('scala-riduci'),
          focusNode: _focusRiduci,
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.text_decrease,
            semanticLabel: 'Riduci il testo (Ctrl −)',
          ),
          onPressed: livelloVicino(stato.scala, -1) == null
              ? null
              : () => _passo(-1),
        ),
        Text('Testo ${stato.scala} %', style: tema.textTheme.labelMedium),
        IconButton(
          key: const ValueKey('scala-ingrandisci'),
          focusNode: _focusIngrandisci,
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.text_increase,
            semanticLabel: 'Ingrandisci il testo (Ctrl +)',
          ),
          onPressed: livelloVicino(stato.scala, 1) == null
              ? null
              : () => _passo(1),
        ),
      ],
    );
  }
}
