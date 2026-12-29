import 'package:material_ui/material_ui.dart';

import '../dominio/testi_scheda.dart';

const _giorni = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];

/// Le selezioni rapide (Specifiche 5.2).
const _rapide = {'Solo weekend': 96, 'Venerdì–domenica': 112, 'Tutti': 127};

/// I giorni preferiti: 7 caselle e le selezioni rapide (DFE-84). Il valore è
/// la maschera del contratto, lunedì 1 … domenica 64; nessuna casella vale
/// «tutti i giorni».
class CampoGiorniPreferiti extends StatelessWidget {
  const CampoGiorniPreferiti({
    super.key,
    required this.maschera,
    required this.onChanged,
  });

  final int maschera;

  /// `null` se il campo è bloccato.
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final cambia = onChanged;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Giorni preferiti', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < _giorni.length; i++)
              // Una sola voce per i lettori di schermo: nome e casella.
              MergeSemantics(
                child: InkWell(
                  canRequestFocus: false,
                  onTap: cambia == null
                      ? null
                      : () => cambia(maschera ^ (1 << i)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: maschera & (1 << i) != 0,
                        onChanged: cambia == null
                            ? null
                            : (_) => cambia(maschera ^ (1 << i)),
                      ),
                      Text(_giorni[i]),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: etichetta, value: valore)
                in _rapide.entries)
              OutlinedButton(
                onPressed: cambia == null ? null : () => cambia(valore),
                child: Text(etichetta),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Preferiti: ${testoGiorniPreferiti(maschera == 0 ? null : maschera)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
