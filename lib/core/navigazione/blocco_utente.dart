import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/dati/servizio_accesso.dart';
import '../api/provider_api.dart';
import 'conferma_chiusura.dart';

/// Chi è collegato e il pulsante «Esci» (DFE-41, DFE-51). Sta in fondo al
/// menu laterale, o nella pagina di chi non ha funzioni.
class BloccoUtente extends ConsumerWidget {
  const BloccoUtente({super.key});

  Future<void> _esci(BuildContext context, WidgetRef ref) async {
    final procedi = await confermaSeScritturaInCorso(
      scritture: ref.read(scrittureInCorsoProvider),
      contesto: context,
      uscita: true,
    );
    if (procedi) await ref.read(servizioAccessoProvider.notifier).esci();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessione = ref.watch(sessioneProvider);
    if (sessione == null) return const SizedBox.shrink();
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(sessione.nomeCompleto, style: tema.textTheme.titleSmall),
          Text(sessione.ruolo.etichetta, style: tema.textTheme.bodySmall),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => unawaited(_esci(context, ref)),
            child: const Text('Esci'),
          ),
        ],
      ),
    );
  }
}
