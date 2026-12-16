import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';

import 'core/api/provider_api.dart';
import 'core/configurazione/ambiente_postazione.dart';
import 'core/configurazione/configurazione.dart';
import 'core/configurazione/errore_configurazione.dart';
import 'core/configurazione/postazione.dart';
import 'core/connessione/copertura_connessione.dart';

/// Legge configurazione e dati della postazione (DFE-8) e apre l'app.
///
/// Se un file manca o è sbagliato, apre solo una schermata con il messaggio:
/// senza indirizzo del Server e senza identificativo del PC non si può fare
/// niente. [creaAmbiente] e [sostituzioni] sono parametri per i test: non
/// toccare i file veri e non usare la rete vera.
void avvia(
  AmbientePostazione Function() creaAmbiente, {
  List<Override> sostituzioni = const [],
}) {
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
          ...sostituzioni,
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
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fratres Manager',
    // Indicatore e copertura del collegamento (P6): in P8 passano al `builder`
    // di `MaterialApp.router` senza cambiare.
    builder: (context, child) => GuscioConnessione(child: child!),
    home: const Scaffold(body: Center(child: Text('Fratres Manager'))),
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
