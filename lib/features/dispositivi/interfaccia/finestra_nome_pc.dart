import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/invio_scrittura.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/chiudi_finestra.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/modulo_aperto.dart';
import '../dati/repository_dispositivi.dart';
import '../dominio/pc.dart';
import 'esito_pc.dart';

/// «Rinomina» (DFE-62). Si chiude con un [EsitoPc] quando la scrittura riesce
/// o c'è un conflitto; con `null` se l'operatore annulla.
class FinestraNomePc extends ConsumerStatefulWidget {
  const FinestraNomePc({super.key, required this.pc});

  final Pc pc;

  @override
  ConsumerState<FinestraNomePc> createState() => _StatoFinestraNomePc();
}

class _StatoFinestraNomePc extends ConsumerState<FinestraNomePc> {
  final _chiave = GlobalKey<FormState>();
  late final TextEditingController _nome;
  late final InvioScrittura _invio;
  late final ModuloAperto _modulo;

  /// Vero quando la finestra si sta chiudendo e non c'è più niente da perdere.
  bool _conclusa = false;

  @override
  void initState() {
    super.initState();
    _nome = TextEditingController(text: widget.pc.nome);
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
      messaggioModificato: messaggioPcModificato,
    );
    _modulo = ref.read(moduloApertoProvider)..registra(_statoModulo);
  }

  @override
  void dispose() {
    _modulo.togli(_statoModulo);
    _nome.dispose();
    super.dispose();
  }

  bool get _cambiato => _nome.text.trim() != widget.pc.nome;

  /// Che cosa si perde chiudendo l'app adesso (DFE-94).
  StatoModulo _statoModulo() {
    if (_conclusa) return const ModuloPulito();
    if (_invio.inCorso) return const ModuloInInvio();
    if (_invio.esitoIncerto) return abbandonoModificaIncerta;
    return _cambiato ? abbandonoModifiche : const ModuloPulito();
  }

  Future<void> _salva() async {
    if (_invio.inCorso) return;
    // Dopo un esito incerto il campo è bloccato e già controllato.
    if (!_invio.operazioneAperta && !_chiave.currentState!.validate()) return;
    final repository = ref.read(repositoryDispositiviProvider);
    final pc = widget.pc;
    final nome = _nome.text.trim();

    final invio = _invio.invia(
      (operazione, _) => repository.rinomina(
        operazione,
        id: pc.id,
        versione: pc.versione,
        nome: nome,
      ),
    );
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      _conclusa = true;
      chiudiFinestra(
        context,
        EsitoPc.riuscita(
          risposta,
          versione: pc.versione,
          conferma: 'Nome del PC modificato.',
        ),
      );
      return;
    }
    if (_invio.conflitto case final conflitto?) {
      _conclusa = true;
      chiudiFinestra(context, EsitoPc(errore: conflitto));
      return;
    }
    setState(() {});
  }

  /// Chiude la finestra. Se non si sa se la scrittura sia avvenuta, la pagina
  /// rilegge l'elenco e lo dice. Durante l'invio non si chiude.
  void _chiudi() {
    if (_invio.inCorso) return;
    Navigator.of(context).pop(
      _invio.esitoIncerto ? const EsitoPc(errore: messaggioEsitoIncerto) : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final errore = _invio.errore;
    final bloccato = _invio.operazioneAperta || _invio.inCorso;
    final puoSalvare = !_invio.inCorso && (_cambiato || _invio.esitoIncerto);

    return FinestraProtetta(
      child: PopScope(
        canPop: !_invio.operazioneAperta,
        onPopInvokedWithResult: (chiusa, _) {
          if (chiusa) {
            _conclusa = true;
          } else {
            _chiudi();
          }
        },
        child: AlertDialog(
          scrollable: true,
          title: const Text('Rinomina il PC'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: _chiave,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (errore != null) ...[
                    RiquadroMessaggio(
                      testo: _invio.esitoIncerto
                          ? '${errore.messaggio} Non so se la modifica è stata '
                                'registrata: «Riprova» la invia di nuovo senza '
                                'duplicarla.'
                          : errore.messaggio,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _nome,
                    enabled: !bloccato,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Nome del PC'),
                    validator: controllaNomePc,
                    onChanged: (_) => setState(() {}),
                    onFieldSubmitted: (_) {
                      if (puoSalvare) _salva();
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: _invio.inCorso ? null : _chiudi,
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: puoSalvare ? _salva : null,
              child: Text(_invio.esitoIncerto ? 'Riprova' : 'Salva'),
            ),
          ],
        ),
      ),
    );
  }
}
