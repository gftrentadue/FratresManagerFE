import 'package:material_ui/material_ui.dart';

import 'blocco_utente.dart';

/// Per chi non ha funzioni in questa versione (LIVELLO_2 e LIVELLO_3,
/// DFE-50): nessun menu, solo chi è collegato e «Esci».
class PaginaNessunaFunzione extends StatelessWidget {
  const PaginaNessunaFunzione({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nessuna funzione disponibile in questa versione',
                style: tema.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Le funzioni del tuo profilo arriveranno nelle prossime '
                'versioni.',
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: BloccoUtente(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
