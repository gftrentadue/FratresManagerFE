import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/invio_scrittura.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/api/sessione.dart';
import '../../../core/interfaccia/chiudi_finestra.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/modulo_aperto.dart';
import '../dati/repository_utenze.dart';
import '../dominio/azioni_utenza.dart';
import '../dominio/utenza.dart';
import 'esito_finestra.dart';

const _abbandonoCreazione = ModuloDaConfermare(
  titolo: 'Abbandonare la nuova utenza?',
  testo: 'L\'utenza non è stata creata: i dati scritti andranno persi.',
);

const _creazioneIncerta = ModuloDaConfermare(
  titolo: 'Non so se l\'utenza è stata creata',
  testo:
      'Prima di crearla di nuovo, controlla l\'elenco: potrebbe già esserci.',
);

/// Creazione e modifica di un'utenza (DFE-56). Con [utenza] `null` crea.
///
/// Si chiude con un [EsitoFinestra] quando la scrittura riesce o c'è un
/// conflitto di versione; con `null` se l'operatore annulla.
class FinestraModulo extends ConsumerStatefulWidget {
  const FinestraModulo({super.key, this.utenza});

  final Utenza? utenza;

  @override
  ConsumerState<FinestraModulo> createState() => _StatoFinestraModulo();
}

class _StatoFinestraModulo extends ConsumerState<FinestraModulo> {
  final _chiave = GlobalKey<FormState>();
  late final TextEditingController _nome;
  late final TextEditingController _cognome;
  Ruolo? _ruolo;
  late final InvioScrittura _invio;
  late final ModuloAperto _modulo;

  /// Vero quando la finestra si sta chiudendo e non c'è più niente da perdere.
  bool _conclusa = false;

  /// Vero dopo un «Crea utenza» o «Salva» con dati non validi: solo da lì i
  /// campi si controllano mentre si scrive (DFE-73).
  bool _controllaMentreScrive = false;

  Utenza? get _utenza => widget.utenza;
  bool get _creazione => _utenza == null;

  @override
  void initState() {
    super.initState();
    _nome = TextEditingController(text: _utenza?.nome ?? '');
    _cognome = TextEditingController(text: _utenza?.cognome ?? '');
    // Nella creazione il ruolo non ha un valore iniziale: si sceglie (DFE-56).
    _ruolo = _utenza?.ruolo;
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
      messaggioModificato: messaggioUtenzaModificata,
    );
    _modulo = ref.read(moduloApertoProvider)..registra(_statoModulo);
  }

  @override
  void dispose() {
    _modulo.togli(_statoModulo);
    _nome.dispose();
    _cognome.dispose();
    super.dispose();
  }

  /// I campi cambiati rispetto all'utenza letta (modifica).
  String? get _nomeCambiato =>
      _nome.text.trim() == _utenza!.nome ? null : _nome.text.trim();
  String? get _cognomeCambiato =>
      _cognome.text.trim() == _utenza!.cognome ? null : _cognome.text.trim();
  Ruolo? get _ruoloCambiato => _ruolo == _utenza!.ruolo ? null : _ruolo;

  bool get _qualcosaCambiato =>
      _creazione ||
      _nomeCambiato != null ||
      _cognomeCambiato != null ||
      _ruoloCambiato != null;

  /// Che cosa si perde chiudendo l'app adesso (DFE-94).
  StatoModulo _statoModulo() {
    if (_conclusa) return const ModuloPulito();
    if (_invio.inCorso) return const ModuloInInvio();
    if (_invio.esitoIncerto) {
      return _creazione ? _creazioneIncerta : abbandonoModificaIncerta;
    }
    if (_creazione) {
      final vuoto =
          _nome.text.trim().isEmpty &&
          _cognome.text.trim().isEmpty &&
          _ruolo == null;
      return vuoto ? const ModuloPulito() : _abbandonoCreazione;
    }
    return _qualcosaCambiato ? abbandonoModifiche : const ModuloPulito();
  }

  Future<void> _salva() async {
    if (_invio.inCorso) return;
    // Dopo un esito incerto i campi sono bloccati e già controllati.
    if (!_invio.operazioneAperta && !_chiave.currentState!.validate()) {
      setState(() => _controllaMentreScrive = true);
      return;
    }
    final repository = ref.read(repositoryUtenzeProvider);
    final nome = _nome.text.trim();
    final cognome = _cognome.text.trim();
    final nomeCambiato = _creazione ? null : _nomeCambiato;
    final cognomeCambiato = _creazione ? null : _cognomeCambiato;
    final ruoloCambiato = _creazione ? null : _ruoloCambiato;

    final invio = _invio.invia(
      (operazione, _) => _creazione
          ? repository.crea(
              operazione,
              nome: nome,
              cognome: cognome,
              ruolo: _ruolo!,
            )
          : repository.modifica(
              operazione,
              id: _utenza!.id,
              versione: _utenza!.versione,
              nome: nomeCambiato,
              cognome: cognomeCambiato,
              ruolo: ruoloCambiato,
            ),
    );
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      _conclusa = true;
      chiudiFinestra(
        context,
        EsitoFinestra(
          conferma: _creazione ? null : 'Utenza modificata.',
          avviso: risposta.avviso,
          informazione:
              !_creazione && risposta.richiedeRilettura(_utenza!.versione)
              ? messaggioUtenzaCambiata
              : null,
          offerta: _creazione
              ? OffertaCodice(
                  idUtenza: risposta.id,
                  motivo: MotivoOfferta.creata,
                  nomeUtente: risposta.dati['nome_utente'] as String?,
                )
              : null,
        ),
      );
      return;
    }
    if (_invio.conflitto case final conflitto?) {
      _conclusa = true;
      chiudiFinestra(context, EsitoFinestra(errore: conflitto));
      return;
    }
    setState(() {});
  }

  /// Chiude la finestra. Se non si sa se la scrittura sia avvenuta, la pagina
  /// rilegge l'elenco e lo dice (DFE-57). Durante l'invio non si chiude.
  void _chiudi() {
    if (_invio.inCorso) return;
    Navigator.of(context).pop(
      _invio.esitoIncerto
          ? const EsitoFinestra(errore: messaggioEsitoIncerto)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessione = ref.watch(sessioneProvider);
    final operatore = sessione?.ruolo ?? Ruolo.livello2;
    final suSeStesso = _utenza != null && _utenza!.id == sessione?.id;
    final ruoli = {...ruoliAssegnabili(operatore), ?_utenza?.ruolo}.toList();
    final bloccato = _invio.operazioneAperta || _invio.inCorso;
    final errore = _invio.errore;

    final String etichettaSalva;
    if (_invio.esitoIncerto) {
      etichettaSalva = 'Riprova';
    } else {
      etichettaSalva = _creazione ? 'Crea utenza' : 'Salva';
    }
    final puoSalvare =
        !_invio.inCorso && (_qualcosaCambiato || _invio.esitoIncerto);

    return FinestraProtetta(
      // Esc e il clic fuori passano da `_chiudi`: con un'operazione aperta non
      // chiudono da soli (si perderebbero i dati scritti e l'esito).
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
          title: Text(_creazione ? 'Nuova utenza' : 'Modifica utenza'),
          content: SizedBox(
            width: 440,
            child: Form(
              key: _chiave,
              autovalidateMode: _controllaMentreScrive
                  ? AutovalidateMode.always
                  : AutovalidateMode.disabled,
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
                  if (!_creazione) ...[
                    Text(
                      'Nome utente: ${_utenza!.nomeUtente}',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _nome,
                    enabled: !bloccato,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Nome'),
                    validator: (v) => controllaNomeUtenza(v, campo: 'nome'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _cognome,
                    enabled: !bloccato,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Cognome'),
                    validator: (v) => controllaNomeUtenza(v, campo: 'cognome'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<Ruolo>(
                    initialValue: _ruolo,
                    isExpanded: true,
                    hint: const Text('Scegli il ruolo'),
                    validator: (v) => v == null ? 'Scegli il ruolo.' : null,
                    decoration: InputDecoration(
                      labelText: 'Ruolo',
                      helperText: suSeStesso
                          ? 'Il tuo ruolo non si cambia.'
                          : null,
                    ),
                    items: [
                      for (final ruolo in ruoli)
                        DropdownMenuItem(
                          value: ruolo,
                          child: Text(ruolo.etichetta),
                        ),
                    ],
                    onChanged: bloccato || suSeStesso
                        ? null
                        : (nuovo) => setState(() => _ruolo = nuovo),
                  ),
                  if (_creazione) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Il nome utente lo sceglie il Server.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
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
              child: Text(etichettaSalva),
            ),
          ],
        ),
      ),
    );
  }
}
