import 'package:material_ui/material_ui.dart';

/// Pagina centrata per le schermate di accesso: scorre se non ci sta (per
/// esempio a 150 %).
class ContenitoreAccesso extends StatelessWidget {
  const ContenitoreAccesso({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}
