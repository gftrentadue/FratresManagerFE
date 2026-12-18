import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/provider_api.dart';
import 'blocco_utente.dart';
import 'voci_menu.dart';

/// Larghezza della colonna del menu (DFE-51): il testo che non ci sta va a
/// capo, la colonna non cresce con la scala.
const larghezzaMenu = 256.0;

/// Il guscio delle pagine protette (DFE-51): a sinistra il menu del ruolo con,
/// sotto, chi è collegato e «Esci»; a destra la pagina. Con meno di due voci
/// non c'è menu (un `NavigationRail` ne vuole almeno due, DFE-50). Dove e come
/// compare il menu sta tutto qui, così sugli schermi stretti potrà cambiare
/// forma (DFE-19).
class GuscioApp extends ConsumerWidget {
  const GuscioApp({super.key, required this.percorso, required this.child});

  /// Il percorso della pagina aperta, per evidenziare la voce.
  final String percorso;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ruolo = ref.watch(sessioneProvider.select((s) => s?.ruolo));
    final voci = ruolo == null ? const <VoceMenu>[] : vociMenu(ruolo);
    if (voci.length < 2) return Scaffold(body: child);

    final indice = voci.indexWhere((voce) => voce.percorso == percorso);
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: larghezzaMenu,
            child: Column(
              children: [
                Expanded(
                  child: NavigationRail(
                    extended: true,
                    minExtendedWidth: larghezzaMenu,
                    selectedIndex: indice < 0 ? null : indice,
                    onDestinationSelected: (i) => context.go(voci[i].percorso),
                    destinations: [
                      for (final voce in voci)
                        NavigationRailDestination(
                          icon: Icon(voce.icona),
                          label: Text(voce.etichetta),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const BloccoUtente(),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}
