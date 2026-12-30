import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/dati/servizio_accesso.dart';
import '../api/provider_api.dart';
import 'conferma_chiusura.dart';
import 'modulo_aperto.dart';

/// Chi è collegato e il pulsante «Esci» (DFE-41, DFE-51). Sta in fondo al
/// menu laterale, o nella pagina di chi non ha funzioni.
class BloccoUtente extends ConsumerWidget {
  const BloccoUtente({super.key});

  Future<void> _esci(BuildContext context, WidgetRef ref) async {
    final scritture = ref.read(scrittureInCorsoProvider);
    final modulo = ref.read(moduloApertoProvider);
    // Si chiede sempre, con una domanda sola (DFE-93): con una scrittura in
    // volo vale quella (DFE-42), altrimenti quella sull'uscita, che dice che
    // cosa si perde se si perde qualcosa. Si chiede prima di chiudere la
    // sessione: dopo, la pagina se ne va senza domande.
    final procedi = scritture.ciSono
        ? await confermaSeScritturaInCorso(
            scritture: scritture,
            modulo: modulo,
            contesto: context,
            uscita: true,
          )
        : await confermaAbbandono(
            modulo: modulo,
            contesto: context,
            uscita: Uscita.utente,
          );
    if (procedi && context.mounted) {
      await ref.read(servizioAccessoProvider.notifier).esci();
    }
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
