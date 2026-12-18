import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api/provider_api.dart';
import 'core/api/sessione.dart';
import 'core/connessione/copertura_connessione.dart';
import 'core/connessione/servizio_connessione.dart';
import 'core/connessione/stato_connessione.dart';
import 'features/accesso/dati/servizio_accesso.dart';
import 'features/accesso/dominio/primo_accesso_in_corso.dart';
import 'features/accesso/interfaccia/schermata_login.dart';
import 'features/accesso/interfaccia/schermata_primo_accesso.dart';

const percorsoAccesso = '/accesso';
const percorsoPrimoAccesso = '/accesso/primo';
const percorsoPrincipale = '/';

/// Dove mandare chi chiede [dove] (DFE-38), o `null` se può restare.
///
/// Senza sessione si vede solo l'accesso (e, dopo il 409, la scelta della
/// password); con la sessione, le pagine protette.
String? destinazione({
  required String dove,
  required bool conSessione,
  required bool primoAccessoInCorso,
}) {
  if (conSessione) {
    // Per ora l'unica pagina protetta è la principale: ogni altro percorso,
    // anche sconosciuto, ci porta lì. P8 aggiunge le pagine del menu.
    return dove == percorsoPrincipale ? null : percorsoPrincipale;
  }
  final voluta = primoAccessoInCorso ? percorsoPrimoAccesso : percorsoAccesso;
  return dove == voluta ? null : voluta;
}

/// Il router si crea una sola volta; la sessione e il primo accesso in corso
/// lo fanno rivalutare con `refreshListenable` (DFE-38).
final routerProvider = Provider<GoRouter>((ref) {
  final cambiato = ValueNotifier<int>(0);
  ref.listen<Sessione?>(sessioneProvider, (_, _) => cambiato.value++);
  ref.listen<PrimoAccessoInCorso?>(
    primoAccessoProvider,
    (_, _) => cambiato.value++,
  );
  final router = GoRouter(
    initialLocation: percorsoPrincipale,
    refreshListenable: cambiato,
    redirect: (context, stato) => destinazione(
      dove: stato.uri.path,
      conSessione: ref.read(sessioneProvider) != null,
      primoAccessoInCorso: ref.read(primoAccessoProvider) != null,
    ),
    routes: [
      GoRoute(
        path: percorsoAccesso,
        builder: (context, stato) => const SchermataLogin(),
      ),
      GoRoute(
        path: percorsoPrimoAccesso,
        builder: (context, stato) => const SchermataPrimoAccesso(),
      ),
      GoRoute(
        path: percorsoPrincipale,
        builder: (context, stato) => const _PaginaProvvisoria(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    cambiato.dispose();
  });
  return router;
});

/// L'app: router, guscio del collegamento (P6) e uscita alla chiusura della
/// finestra (DFE-42). Tema, menu e scala del testo arrivano in P8.
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _StatoApp();
}

class _StatoApp extends ConsumerState<App> {
  late final AppLifecycleListener _ascoltoChiusura;

  @override
  void initState() {
    super.initState();
    _ascoltoChiusura = AppLifecycleListener(onExitRequested: _chiusura);
  }

  @override
  void dispose() {
    _ascoltoChiusura.dispose();
    super.dispose();
  }

  /// Prima di chiudere si prova l'uscita, al massimo [limiteUscita] (DFE-42).
  Future<AppExitResponse> _chiusura() async {
    await ref
        .read(servizioAccessoProvider.notifier)
        .uscitaPerChiusura(
          collegato: ref.read(connessioneProvider) == const Collegato(),
        );
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Fratres Manager',
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) => GuscioConnessione(child: child!),
  );
}

// Pagina protetta provvisoria: in P8 la sostituisce il guscio con il menu.
class _PaginaProvvisoria extends ConsumerWidget {
  const _PaginaProvvisoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessione = ref.watch(sessioneProvider);
    if (sessione == null) return const SizedBox.shrink();
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Accesso eseguito come ${sessione.nomeCompleto} '
              '(${sessione.ruolo.etichetta})',
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () =>
                  unawaited(ref.read(servizioAccessoProvider.notifier).esci()),
              child: const Text('Esci'),
            ),
          ],
        ),
      ),
    );
  }
}
