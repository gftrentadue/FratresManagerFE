import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api/provider_api.dart';
import 'core/configurazione/ambiente_postazione.dart';
import 'core/configurazione/configurazione.dart';
import 'core/configurazione/errore_configurazione.dart';
import 'core/configurazione/postazione.dart';

/// Legge configurazione e dati della postazione (DFE-8) e apre l'app.
///
/// Se un file manca o è sbagliato, apre solo una schermata con il messaggio:
/// senza indirizzo del Server e senza identificativo del PC non si può fare
/// niente. [creaAmbiente] è un parametro per non toccare i file veri nei test.
void avvia(AmbientePostazione Function() creaAmbiente) {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final ambiente = creaAmbiente();
    final configurazione = leggiConfigurazione(ambiente);
    final postazione = ArchivioPostazione(ambiente).carica();
    runApp(
      ProviderScope(
        retry: nessunRitento,
        overrides: [
          configurazioneProvider.overrideWithValue(configurazione),
          postazioneProvider.overrideWithValue(postazione),
        ],
        child: const _AppProvvisoria(),
      ),
    );
  } on ErroreConfigurazione catch (errore) {
    runApp(SchermataErroreConfigurazione(messaggio: errore.messaggio));
  }
}

// Guscio provvisorio: tema, router e accesso arrivano in P7 e P8.
class _AppProvvisoria extends StatelessWidget {
  const _AppProvvisoria();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'Fratres Manager',
    home: Scaffold(body: Center(child: Text('Fratres Manager'))),
  );
}

/// Mostrata al posto dell'app quando la configurazione non si può leggere.
class SchermataErroreConfigurazione extends StatelessWidget {
  const SchermataErroreConfigurazione({super.key, required this.messaggio});

  final String messaggio;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fratres Manager',
    home: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Non si può avviare Fratres Manager',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                SelectableText(messaggio),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
