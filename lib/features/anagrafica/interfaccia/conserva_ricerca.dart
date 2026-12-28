import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dati/ricerca_donatori.dart';

/// Tiene testo e risultati della ricerca finché [child] è nell'albero (DFE-79).
///
/// Va attorno al guscio delle pagine protette: passando da una pagina all'altra
/// la ricerca resta, con l'uscita il guscio sparisce e lei con lui.
class ConservaRicerca extends ConsumerWidget {
  const ConservaRicerca({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(ricercaDonatoriProvider, (_, _) {});
    return child;
  }
}
