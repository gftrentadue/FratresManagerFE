import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';

/// Chiude la finestra se la sessione finisce (uscita, sessione chiusa dal
/// Server): le finestre stanno sopra il router e non sparirebbero da sole.
/// Chi ha un dato che non deve restare (il codice di primo accesso) lo perde
/// perché lo stato della finestra viene eliminato.
///
/// Vale anche per una finestra aperta quando la sessione è già finita (una
/// lettura che riceve 401 subito prima di aprirla).
class FinestraProtetta extends ConsumerWidget {
  const FinestraProtetta({super.key, required this.child});

  final Widget child;

  void _chiudi(BuildContext context) {
    final percorso = ModalRoute.of(context);
    if (percorso != null && percorso.isActive) {
      Navigator.of(context).removeRoute(percorso);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(sessioneProvider, (_, nuova) {
      if (nuova == null) _chiudi(context);
    });
    if (ref.read(sessioneProvider) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) _chiudi(context);
      });
    }
    return child;
  }
}
