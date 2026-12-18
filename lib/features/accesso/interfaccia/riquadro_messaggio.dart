import 'package:material_ui/material_ui.dart';

/// Il messaggio sopra il modulo: un errore, o l'avviso che la sessione è
/// terminata. Il testo non dipende solo dal colore (DFE-43).
class RiquadroMessaggio extends StatelessWidget {
  const RiquadroMessaggio({super.key, required this.testo, this.errore = true});

  final String testo;
  final bool errore;

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    final sfondo = errore ? colori.errorContainer : colori.secondaryContainer;
    final primo = errore
        ? colori.onErrorContainer
        : colori.onSecondaryContainer;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: sfondo,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                errore ? Icons.error_outline : Icons.info_outline,
                color: primo,
              ),
              const SizedBox(width: 12),
              Expanded(
                // `Text`, non `SelectableText`: questo prenderebbe il fuoco con Tab
                // prima del nome utente.
                child: Text(testo, style: TextStyle(color: primo)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
