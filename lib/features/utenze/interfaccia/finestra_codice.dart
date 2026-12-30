import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/errore_api.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/modulo_aperto.dart';
import '../dati/appunti_riservati.dart';
import '../dati/repository_utenze.dart';
import '../dominio/codice_primo_accesso.dart';
import 'esito_finestra.dart';

const _codiceASchermo = ModuloDaConfermare(
  titolo: 'Chiudere senza aver consegnato il codice?',
  testo:
      'Il codice non si può rileggere: se non l\'hai consegnato, ne servirà '
      'uno nuovo.',
);

/// L'offerta di generare il codice subito dopo creazione, reimpostazione o
/// riattivazione (DFE-56, DFE-59). Si chiude con `true` se l'operatore vuole
/// generarlo.
class FinestraOffertaCodice extends StatelessWidget {
  const FinestraOffertaCodice({
    super.key,
    required this.motivo,
    required this.nomeUtente,
  });

  final MotivoOfferta motivo;
  final String? nomeUtente;

  @override
  Widget build(BuildContext context) {
    final chi = nomeUtente == null ? '' : ' «$nomeUtente»';
    final (titolo, testo) = switch (motivo) {
      MotivoOfferta.creata => (
        'Utenza creata',
        'L\'utenza$chi è pronta, ma l\'utente non può ancora entrare: '
            'serve il codice di primo accesso.',
      ),
      MotivoOfferta.reimpostata => (
        'Password reimpostata',
        'L\'utente$chi non può più entrare con la password di prima: '
            'serve un nuovo codice di primo accesso.',
      ),
      MotivoOfferta.riattivata => (
        'Utenza riattivata',
        'L\'utente$chi torna al primo accesso: serve un nuovo codice.',
      ),
    };
    return FinestraProtetta(
      child: AlertDialog(
        scrollable: true,
        title: Text(titolo),
        content: SizedBox(width: 440, child: Text(testo)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Non ora'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Genera il codice di primo accesso'),
          ),
        ],
      ),
    );
  }
}

/// Genera il codice e lo mostra **una sola volta** (DFE-59).
///
/// La richiesta è l'unica senza `X-Operazione`: ogni risposta è un codice
/// nuovo che annulla il precedente, quindi non si ripete da sola. Il codice
/// vive solo nello stato di questa finestra, che non si chiude con Esc né con
/// un clic fuori, e sparisce con lei.
class FinestraCodice extends ConsumerStatefulWidget {
  const FinestraCodice({
    super.key,
    required this.idUtenza,
    required this.nomeUtente,
  });

  final String idUtenza;
  final String? nomeUtente;

  @override
  ConsumerState<FinestraCodice> createState() => _StatoFinestraCodice();
}

class _StatoFinestraCodice extends ConsumerState<FinestraCodice> {
  CodicePrimoAccesso? _codice;
  ErroreApi? _errore;
  // La richiesta parte appena si apre la finestra.
  bool _inCorso = true;
  bool _copiato = false;
  bool _copiaFallita = false;

  /// Vero dopo «Ho consegnato il codice»: non c'è più niente da perdere.
  bool _consegnato = false;
  late final ModuloAperto _modulo;

  @override
  void initState() {
    super.initState();
    _modulo = ref.read(moduloApertoProvider)
      ..registra(_statoModulo, primaDiChiudere: _svuotaAppunti);
    _invia();
  }

  /// Che cosa si perde chiudendo l'app adesso (DFE-94): il codice a schermo,
  /// anche se copiato. Senza codice, niente.
  StatoModulo _statoModulo() {
    if (_consegnato) return const ModuloPulito();
    if (_inCorso) return const ModuloInInvio();
    return _codice == null ? const ModuloPulito() : _codiceASchermo;
  }

  /// Toglie dagli appunti il codice copiato, se è ancora lì (DFE-59). Vale
  /// quando la finestra sparisce e prima che l'app si chiuda (DFE-96).
  Future<void> _svuotaAppunti() {
    final copiato = _copiato ? _codice?.perLaCopia : null;
    return copiato == null ? Future.value() : svuotaAppuntiSe(copiato);
  }

  /// Un nuovo codice, dopo un errore: l'operatore lo chiede di nuovo.
  void _rigenera() {
    if (_inCorso) return;
    setState(() {
      _inCorso = true;
      _errore = null;
    });
    _invia();
  }

  Future<void> _invia() async {
    try {
      final codice = await ref
          .read(scrittureInCorsoProvider)
          .segui(
            () => ref
                .read(repositoryUtenzeProvider)
                .generaCodice(widget.idUtenza),
          );
      if (!mounted) return;
      setState(() {
        _codice = codice;
        _inCorso = false;
      });
    } on ErroreApi catch (errore) {
      if (!mounted) return;
      setState(() {
        _errore = errore;
        _inCorso = false;
      });
    }
  }

  Future<void> _copia() async {
    try {
      await copiaRiservata(_codice!.perLaCopia);
    } on Exception {
      if (mounted) setState(() => _copiaFallita = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _copiato = true;
      _copiaFallita = false;
    });
  }

  @override
  void dispose() {
    _modulo.togli(_statoModulo);
    // Il codice non resta negli appunti dopo la consegna (DFE-59).
    unawaited(_svuotaAppunti());
    super.dispose();
  }

  /// Rete caduta o risposta illeggibile: il Server può aver già generato un
  /// codice che nessuno ha visto.
  bool get _esitoIncerto {
    final errore = _errore;
    if (errore == null) return false;
    // Un errore chiaro del Server (4xx) non ha generato niente; un 5xx no.
    return errore is! ErroreServer || errore.statoHttp >= 500;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final codice = _codice;
    final chiudibile = codice == null && !_inCorso;

    final Widget corpo;
    if (codice != null) {
      corpo = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.nomeUtente != null)
            Text('Nome utente: ${widget.nomeUtente}'),
          const SizedBox(height: 16),
          Semantics(
            label: 'Codice di primo accesso',
            child: Text(
              codice.valore,
              style: tema.textTheme.headlineMedium?.copyWith(
                fontFamily: 'Consolas',
                fontFamilyFallback: const ['Courier New', 'monospace'],
                letterSpacing: 4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _copia,
              icon: const Icon(Icons.copy),
              label: Text(_copiato ? 'Copiato' : 'Copia'),
            ),
          ),
          const SizedBox(height: 16),
          if (_copiaFallita) ...[
            const RiquadroMessaggio(
              testo:
                  'Copia non riuscita: riprova, o detta il codice all\'utente.',
            ),
            const SizedBox(height: 16),
          ],
          const RiquadroMessaggio(
            testo:
                'Il codice non si può rileggere: consegnalo ora all\'utente.',
            errore: false,
          ),
        ],
      );
    } else if (_errore case final errore?) {
      corpo = RiquadroMessaggio(
        testo: _esitoIncerto
            ? '${errore.messaggio} Non so se il codice è stato generato: '
                  'generane uno nuovo.'
            : errore.messaggio,
      );
    } else {
      corpo = const Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          SizedBox(width: 16),
          Expanded(child: Text('Genero il codice…')),
        ],
      );
    }

    return FinestraProtetta(
      child: PopScope(
        canPop: chiudibile,
        child: AlertDialog(
          scrollable: true,
          title: const Text('Codice di primo accesso'),
          content: SizedBox(width: 440, child: corpo),
          actions: [
            if (codice != null)
              FilledButton(
                onPressed: () {
                  _consegnato = true;
                  Navigator.of(context).pop();
                },
                child: const Text('Ho consegnato il codice'),
              )
            else ...[
              TextButton(
                onPressed: chiudibile
                    ? () => Navigator.of(context).pop()
                    : null,
                child: const Text('Chiudi'),
              ),
              if (_errore != null)
                FilledButton(
                  onPressed: _inCorso ? null : _rigenera,
                  child: Text(
                    _esitoIncerto ? 'Genera un nuovo codice' : 'Riprova',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
