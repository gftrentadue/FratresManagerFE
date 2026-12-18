import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/provider_api.dart';
import 'barra_connessione.dart';
import 'servizio_connessione.dart';
import 'stato_connessione.dart';

/// Va messo nel `builder` dell'app, attorno al `Navigator` (DFE-34, DFE-35).
///
/// Sopra c'è la copertura quando non si è collegati, sotto la barra con
/// l'indicatore. Il `Navigator` resta sempre montato nello stesso punto
/// dell'albero: un modulo aperto conserva testo e stato, e al ritorno del
/// collegamento si riprende da lì. Mouse, tastiera e lettori di schermo non
/// arrivano alle schermate finché la copertura c'è.
class GuscioConnessione extends ConsumerStatefulWidget {
  const GuscioConnessione({super.key, required this.child, this.barraFinale});

  final Widget child;

  /// Va a destra nella barra in fondo (DFE-49), fuori dalla copertura.
  final Widget? barraFinale;

  @override
  ConsumerState<GuscioConnessione> createState() => _StatoGuscio();
}

class _StatoGuscio extends ConsumerState<GuscioConnessione> {
  /// Dove era il focus quando è apparsa la copertura.
  FocusNode? _focusPrecedente;

  void _cambiato(StatoConnessione? prima, StatoConnessione dopo) {
    final eraCoperto = prima?.coperto ?? false;
    if (dopo.coperto && !eraCoperto) {
      // Il listener scatta prima che `ExcludeFocus` tolga il focus.
      _focusPrecedente = FocusManager.instance.primaryFocus;
    } else if (!dopo.coperto && eraCoperto) {
      final nodo = _focusPrecedente;
      _focusPrecedente = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (nodo != null && nodo.context != null && nodo.canRequestFocus) {
          nodo.requestFocus();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(connessioneProvider, _cambiato);
    final coperto = ref.watch(connessioneProvider).coperto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                excluding: coperto,
                child: ExcludeFocus(excluding: coperto, child: widget.child),
              ),
              // Sempre ultimo: aggiungerlo o toglierlo non smonta il Navigator.
              if (coperto) const Positioned.fill(child: _Copertura()),
            ],
          ),
        ),
        BarraConnessione(finale: widget.barraFinale),
      ],
    );
  }
}

class _Copertura extends StatelessWidget {
  const _Copertura();

  @override
  Widget build(BuildContext context) {
    // Fuori dal Navigator non c'è né un Overlay né un Material: servono per il
    // testo selezionabile (menu, maniglie) e per l'inchiostro del pulsante.
    return Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (_) => Stack(
            fit: StackFit.expand,
            children: [
              ModalBarrier(
                dismissible: false,
                color: Theme.of(context).colorScheme.scrim
                    .withValues(alpha: 0.6),
              ),
              const FocusScope(child: _ContenutoCopertura()),
            ],
          ),
        ),
      ],
    );
  }
}

class _ContenutoCopertura extends ConsumerWidget {
  const _ContenutoCopertura();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stato = ref.watch(connessioneProvider);
    final indirizzo = ref.watch(configurazioneProvider).indirizzoApi.toString();
    final tema = Theme.of(context);

    final (titolo, messaggio, riprovabile) = switch (stato) {
      InVerifica() => (
        'Mi collego al Server…',
        'Un attimo di pazienza: controllo che il Server risponda.',
        false,
      ),
      NonCollegato(:final motivo, :final messaggio, :final verificaInCorso) => (
        motivo.titolo,
        messaggio,
        !verificaInCorso,
      ),
      Collegato() => ('', '', false),
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Material(
            color: tema.colorScheme.surface,
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(titolo, style: tema.textTheme.titleLarge),
                  ),
                  const SizedBox(height: 12),
                  Text(messaggio),
                  const SizedBox(height: 16),
                  Text(
                    'Indirizzo del Server',
                    style: tema.textTheme.labelLarge,
                  ),
                  SelectableText(indirizzo),
                  const SizedBox(height: 20),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      autofocus: true,
                      onPressed: riprovabile
                          ? () => ref
                                .read(connessioneProvider.notifier)
                                .riprovaOra()
                          : null,
                      child: const Text('Riprova ora'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
