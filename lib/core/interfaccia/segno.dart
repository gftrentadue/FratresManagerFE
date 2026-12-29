import 'package:material_ui/material_ui.dart';

/// Un segno accanto a una persona («65 anni», «telefono da verificare»): il
/// testo è scritto per intero, il colore non aggiunge informazioni (DFE-43).
class Segno extends StatelessWidget {
  const Segno(this.testo, {super.key});

  final String testo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tema.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          testo,
          style: tema.textTheme.labelMedium?.copyWith(
            color: tema.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
