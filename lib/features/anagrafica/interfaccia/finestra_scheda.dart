import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/invio_scrittura.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/chiudi_finestra.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/conferma_chiusura.dart';
import '../../../core/navigazione/modulo_aperto.dart';
import '../dati/lettura_scheda.dart';
import '../dati/repository_donatori.dart';
import '../dominio/scheda.dart';
import 'esito_scheda.dart';

const _abbandono = ModuloDaConfermare(
  titolo: 'Abbandonare le modifiche?',
  testo: 'Le modifiche non sono salvate: i dati scritti andranno persi.',
);

const _abbandonoIncerto = ModuloDaConfermare(
  titolo: 'Non so se la modifica è stata registrata',
  testo: 'Prima di ripeterla, controlla la scheda.',
);

/// Il guscio di una finestra che modifica la scheda (`PATCH /donatori/{id}`):
/// invio, errori, «Riprova» con lo stesso corpo e conferma se si chiude l'app
/// con dati scritti (DFE-81). I campi li dà chi la usa.
///
/// Si chiude con un [EsitoScheda] quando c'è qualcosa da rileggere o da aprire;
/// con `null` se l'operatore annulla.
class FinestraScheda extends ConsumerStatefulWidget {
  const FinestraScheda({
    super.key,
    required this.titolo,
    required this.scheda,
    required this.cambiati,
    required this.campi,
    required this.fatto,
    this.etichetta = 'Salva',
  });

  final String titolo;

  /// La scheda letta: identificativo e versione con cui si scrive.
  final Scheda scheda;

  /// I campi da inviare; vuoto se non c'è niente da salvare.
  final Map<String, Object?> Function() cambiati;

  /// I campi della finestra; [bloccato] durante l'invio e finché l'esito è
  /// incerto.
  final List<Widget> Function(bool bloccato) campi;

  /// Che cosa dire a scrittura riuscita.
  final String fatto;

  /// Il pulsante che invia.
  final String etichetta;

  @override
  ConsumerState<FinestraScheda> createState() => _StatoFinestraScheda();
}

class _StatoFinestraScheda extends ConsumerState<FinestraScheda> {
  final _chiave = GlobalKey<FormState>();
  final _chiaveErrore = GlobalKey();

  late final InvioScrittura _invio;
  late final ModuloAperto _modulo;

  /// Il corpo del primo invio: «Riprova» manda lo stesso.
  Map<String, Object?>? _inviato;

  /// Vero quando la finestra si sta chiudendo e non c'è più niente da perdere.
  bool _conclusa = false;

  /// Vero dopo un invio con dati non validi: solo da lì i campi si controllano
  /// mentre si scrive (DFE-73).
  bool _controllaMentreScrive = false;

  @override
  void initState() {
    super.initState();
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
      messaggioModificato: messaggioSchedaModificata,
      codiciDiConflitto: codiciSchedaCambiata,
    );
    _modulo = ref.read(moduloApertoProvider)..registra(_statoModulo);
  }

  @override
  void dispose() {
    _modulo.togli(_statoModulo);
    super.dispose();
  }

  StatoModulo _statoModulo() {
    if (_conclusa) return const ModuloPulito();
    if (_invio.inCorso) return const ModuloInInvio();
    if (_invio.esitoIncerto) return _abbandonoIncerto;
    return widget.cambiati().isEmpty ? const ModuloPulito() : _abbandono;
  }

  /// Porta [contesto] in vista, dopo che la finestra si è ridisegnata.
  void _mostra(BuildContext? Function() contesto) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dove = contesto();
      if (dove == null || !dove.mounted) return;
      Scrollable.ensureVisible(dove, alignment: 0.2);
    });
  }

  Future<void> _salva() async {
    if (_invio.inCorso) return;
    // Dopo un esito incerto i campi sono bloccati e il corpo è quello inviato.
    if (!_invio.operazioneAperta) {
      final errati = _chiave.currentState!.validateGranularly();
      if (errati.isNotEmpty) {
        setState(() => _controllaMentreScrive = true);
        final primo = errati.first;
        _mostra(() => primo.mounted ? primo.context : null);
        return;
      }
      _inviato = widget.cambiati();
    }
    final repository = ref.read(repositoryDonatoriProvider);
    final corpo = _inviato!;
    final letta = widget.scheda;

    final invio = _invio.invia(
      (operazione, _) => repository.modifica(
        operazione,
        id: letta.id,
        versione: letta.versione,
        campi: corpo,
      ),
    );
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      _conclusa = true;
      chiudiFinestra(
        context,
        EsitoScheda.riuscita(
          risposta,
          letta: letta,
          campi: corpo,
          fatto: widget.fatto,
        ),
      );
      return;
    }
    if (_invio.conflitto case final conflitto?) {
      _conclusa = true;
      chiudiFinestra(context, EsitoScheda(errore: conflitto));
      return;
    }
    setState(() {});
    _mostra(() => _chiaveErrore.currentContext);
  }

  /// «Apri la scheda» lascia i dati scritti: prima si chiede, come in «Nuovo
  /// donatore».
  Future<void> _apriEsistente(String id) async {
    final procedi = await confermaAbbandono(
      modulo: _modulo,
      contesto: context,
      uscita: Uscita.pagina,
    );
    if (!procedi || !mounted) return;
    _conclusa = true;
    chiudiFinestra(context, EsitoScheda(apriScheda: id));
  }

  /// Chiude la finestra. Se non si sa se la scrittura sia avvenuta, la pagina
  /// rilegge la scheda e lo dice. Durante l'invio non si chiude.
  void _chiudi() {
    if (_invio.inCorso) return;
    Navigator.of(context).pop(
      _invio.esitoIncerto
          ? const EsitoScheda(errore: messaggioModificaIncerta)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloccato = _invio.operazioneAperta || _invio.inCorso;
    final errore = _invio.errore;
    final esistente = idSchedaStessoCodice(errore);
    final puoSalvare =
        !_invio.inCorso &&
        (_invio.esitoIncerto || widget.cambiati().isNotEmpty);

    return FinestraProtetta(
      // Esc e il clic fuori passano da `_chiudi`: con un'operazione aperta non
      // chiudono da soli (si perderebbero i dati scritti e l'esito).
      child: PopScope(
        canPop: !_invio.operazioneAperta,
        onPopInvokedWithResult: (chiusa, _) {
          if (!chiusa) _chiudi();
        },
        child: AlertDialog(
          scrollable: true,
          title: Text(widget.titolo),
          content: SizedBox(
            width: 440,
            child: Form(
              key: _chiave,
              autovalidateMode: _controllaMentreScrive
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  if (errore != null)
                    KeyedSubtree(
                      key: _chiaveErrore,
                      child: RiquadroMessaggio(
                        testo: _invio.esitoIncerto
                            ? '${errore.messaggio} Non so se la modifica è '
                                  'stata registrata: «Riprova» la invia di '
                                  'nuovo senza duplicarla.'
                            : errore.messaggio,
                      ),
                    ),
                  if (esistente != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: () => _apriEsistente(esistente),
                        child: const Text('Apri la scheda'),
                      ),
                    ),
                  ...widget.campi(bloccato),
                  if (_invio.inCorso) const LinearProgressIndicator(),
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
              child: Text(_invio.esitoIncerto ? 'Riprova' : widget.etichetta),
            ),
          ],
        ),
      ),
    );
  }
}
