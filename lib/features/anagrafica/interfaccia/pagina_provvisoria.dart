import 'package:material_ui/material_ui.dart';

/// Segnaposto delle pagine dell'anagrafica non ancora scritte: la
/// sostituiscono la scheda (P4) e l'inserimento (P5) di FE-2.
class PaginaProvvisoria extends StatelessWidget {
  const PaginaProvvisoria({super.key, required this.titolo});

  final String titolo;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titolo, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Questa pagina non è ancora disponibile.'),
      ],
    ),
  );
}
