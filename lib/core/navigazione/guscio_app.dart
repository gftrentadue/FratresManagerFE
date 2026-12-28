import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../api/provider_api.dart';
import 'blocco_utente.dart';
import 'voci_menu.dart';

/// Larghezza della colonna del menu (DFE-51): il testo che non ci sta va a
/// capo, la colonna non cresce con la scala.
const larghezzaMenu = 256.0;

/// Il guscio delle pagine protette (DFE-51, DFE-78): a sinistra il menu del
/// ruolo con, sotto, chi è collegato e «Esci»; a destra la pagina. Con una
/// voce sola la colonna resta, senza `NavigationRail` che ne vuole almeno due;
/// senza voci non c'è colonna (DFE-50). Dove e come compare il menu sta tutto
/// qui, così sugli schermi stretti potrà cambiare forma (DFE-19).
class GuscioApp extends ConsumerWidget {
  const GuscioApp({super.key, required this.percorso, required this.child});

  /// Il percorso della pagina aperta, per evidenziare la voce.
  final String percorso;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ruolo = ref.watch(sessioneProvider.select((s) => s?.ruolo));
    final voci = ruolo == null ? const <VoceMenu>[] : vociMenu(ruolo);
    if (voci.isEmpty) return Scaffold(body: child);

    // Anche una sottopagina evidenzia la sua voce.
    final indice = voci.indexWhere((voce) => voce.copre(percorso));
    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: larghezzaMenu,
            child: Column(
              children: [
                Expanded(
                  child: voci.length == 1
                      ? _VoceUnica(voce: voci.single, scelta: indice == 0)
                      : NavigationRail(
                          extended: true,
                          // Quattro voci a 150 % possono non starci tutte.
                          scrollable: true,
                          minExtendedWidth: larghezzaMenu,
                          selectedIndex: indice < 0 ? null : indice,
                          onDestinationSelected: (i) =>
                              context.go(voci[i].percorso),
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

/// Il menu di chi ha una voce sola (LIVELLO_2): si tocca per tornare alla sua
/// pagina da una sottopagina.
class _VoceUnica extends StatelessWidget {
  const _VoceUnica({required this.voce, required this.scelta});

  final VoceMenu voce;
  final bool scelta;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      ListTile(
        leading: Icon(voce.icona),
        title: Text(voce.etichetta),
        selected: scelta,
        selectedTileColor: Theme.of(context).colorScheme.secondaryContainer,
        onTap: () => context.go(voce.percorso),
      ),
    ],
  );
}
