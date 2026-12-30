import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/errore_api.dart';
import '../dati/repository_elenchi.dart';
import '../dominio/elenchi.dart';
import '../dominio/nuovo_donatore.dart';

/// La pausa dopo l'ultimo tasto prima di chiedere i comuni.
const pausaRicercaComuni = Duration(milliseconds: 300);

const messaggioComuneDaScegliere = 'Scegli il comune dall\'elenco.';
const messaggioComuniNonDisponibili =
    'Elenco dei comuni non disponibile: modifica il testo per riprovare.';
const messaggioNessunComune = 'Nessun comune trovato.';

// Quando il comune va scelto e l'elenco non lo permette, l'errore dice come
// andare avanti.
const messaggioNessunComuneDaScegliere =
    'Nessun comune trovato: correggi il nome o lascia il campo vuoto.';
const messaggioComuniNonDisponibiliDaScegliere =
    'Elenco dei comuni non disponibile: modifica il testo o lascia il campo '
    'vuoto.';

/// Un comune scritto con i suggerimenti di `GET /comuni` (DFE-84).
///
/// Con [onScelto] il comune si **sceglie** dall'elenco (nascita: si salva il
/// codice), e un testo senza scelta è un errore. Senza, è testo libero con gli
/// stessi suggerimenti (residenza): se l'elenco non risponde si scrive lo
/// stesso.
class CampoComune extends ConsumerStatefulWidget {
  const CampoComune({
    super.key,
    required this.controller,
    required this.etichetta,
    this.scelto,
    this.onScelto,
    this.onChanged,
    this.abilitato = true,
  });

  final TextEditingController controller;
  final String etichetta;

  /// Il comune scelto, per i campi con [onScelto].
  final Comune? scelto;

  /// La scelta dall'elenco, o `null` quando il testo non le corrisponde più.
  final ValueChanged<Comune?>? onScelto;

  /// Il testo cambiato, a tastiera o scegliendo.
  final VoidCallback? onChanged;

  final bool abilitato;

  @override
  ConsumerState<CampoComune> createState() => _StatoCampoComune();
}

class _StatoCampoComune extends ConsumerState<CampoComune> {
  final _fuoco = FocusNode();
  final _chiaveCampo = GlobalKey<FormFieldState<String>>();

  /// L'ultimo testo cercato e la sua risposta: muovere il cursore non fa
  /// ripartire la richiesta.
  String? _cercato;
  Future<List<Comune>>? _risposta;

  /// Che cosa dire sotto il campo dell'ultima ricerca, e per quale testo.
  String? _avviso;
  String? _testoAvviso;

  /// L'avviso, finché il testo scritto è quello cercato.
  String? get _esito =>
      widget.controller.text.trim() == _testoAvviso ? _avviso : null;

  /// La scelta, aggiornata subito: il `Form` ricontrolla i campi prima che
  /// arrivi il nuovo [CampoComune.scelto], e direbbe ancora «Scegli il comune».
  late Comune? _scelto = widget.scelto;

  /// Il testo con cui il campo si è aperto, fino alla prima modifica: finché
  /// è quello non si suggerisce niente, o un Invio nel campo cambierebbe il
  /// comune salvato (`RawAutocomplete` cerca anche al solo muovere il cursore).
  String? _intatto;

  bool get _daElenco => widget.onScelto != null;

  @override
  void initState() {
    super.initState();
    _intatto = widget.controller.text.trim();
  }

  @override
  void didUpdateWidget(CampoComune prima) {
    super.didUpdateWidget(prima);
    if (widget.scelto != prima.scelto) _scelto = widget.scelto;
  }

  @override
  void dispose() {
    _fuoco.dispose();
    super.dispose();
  }

  Future<List<Comune>> _opzioni(TextEditingValue valore) {
    final testo = valore.text.trim();
    if (testo == _intatto) return Future.value(const []);
    _intatto = null;
    if (testo.length < 2) {
      _cercato = null;
      return Future.value(const []);
    }
    if (testo != _cercato) {
      _cercato = testo;
      _risposta = _cerca(testo);
    }
    return _risposta!;
  }

  /// Le risposte superate le scarta `RawAutocomplete`.
  Future<List<Comune>> _cerca(String testo) async {
    await Future<void>.delayed(pausaRicercaComuni);
    if (!mounted || testo != _cercato) return const [];
    try {
      final comuni = await ref
          .read(repositoryElenchiProvider)
          .cercaComuni(testo);
      if (mounted && testo == _cercato) {
        _avvisa(testo, comuni.isEmpty ? messaggioNessunComune : null);
      }
      return comuni;
    } on ErroreApi catch (errore) {
      if (mounted && testo == _cercato) {
        _cercato = null;
        // «L'» ha due caratteri ma una lettera sola: non è un guasto.
        final corta =
            errore is ErroreServer && errore.codice == 'RICERCA_TROPPO_CORTA';
        _avvisa(testo, corta ? null : messaggioComuniNonDisponibili);
      }
      return const [];
    }
  }

  void _avvisa(String testo, String? avviso) {
    setState(() {
      _testoAvviso = testo;
      _avviso = avviso;
    });
    // La risposta arriva dopo il controllo del `Form`: un errore già a video
    // va rifatto.
    final campo = _chiaveCampo.currentState;
    if (campo != null && campo.hasError) campo.validate();
  }

  void _scritto(String testo) {
    // L'avviso di prima non vale per il testo nuovo.
    if (_avviso != null) setState(() {});
    if (_scelto case final scelto? when scelto.nome != testo) {
      _scelto = null;
      widget.onScelto?.call(null);
    }
    widget.onChanged?.call();
  }

  String? _controlla(String? testo) {
    if (!_daElenco || (testo ?? '').trim().isEmpty) return null;
    if (_scelto?.nome == testo) return null;
    return switch (_esito) {
      messaggioNessunComune => messaggioNessunComuneDaScegliere,
      messaggioComuniNonDisponibili => messaggioComuniNonDisponibiliDaScegliere,
      _ => messaggioComuneDaScegliere,
    };
  }

  String? get _aiuto {
    if (_esito case final avviso?) return avviso;
    if (!_daElenco) return null;
    if (_scelto case final scelto?) {
      // Ci sono comuni omonimi: il codice dice quale si è scelto.
      return 'Codice catastale: ${scelto.codiceCatastale}';
    }
    return 'Scrivi 2 lettere e scegli dall\'elenco';
  }

  @override
  Widget build(BuildContext context) => RawAutocomplete<Comune>(
    textEditingController: widget.controller,
    focusNode: _fuoco,
    optionsViewOpenDirection: OptionsViewOpenDirection.mostSpace,
    displayStringForOption: (comune) => comune.nome,
    optionsBuilder: _opzioni,
    onSelected: (comune) {
      setState(() {
        _avviso = null;
        _scelto = comune;
      });
      widget.onScelto?.call(comune);
      widget.onChanged?.call();
    },
    fieldViewBuilder: (context, controller, fuoco, invia) => TextFormField(
      key: _chiaveCampo,
      controller: controller,
      focusNode: fuoco,
      enabled: widget.abilitato,
      inputFormatters: [LengthLimitingTextInputFormatter(Lunghezze.comune)],
      decoration: InputDecoration(
        labelText: widget.etichetta,
        helperText: _aiuto,
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),
      validator: _controlla,
      onChanged: _scritto,
      // Invio sceglie il comune evidenziato e lascia il cursore nel campo.
      onEditingComplete: () {},
      onFieldSubmitted: (_) => invia(),
    ),
    optionsViewBuilder: (context, scegli, comuni) => _Elenco(
      comuni: comuni.toList(),
      onScelto: widget.abilitato ? scegli : null,
    ),
  );
}

/// I suggerimenti, con la riga evidenziata dalle frecce.
class _Elenco extends StatelessWidget {
  const _Elenco({required this.comuni, required this.onScelto});

  final List<Comune> comuni;
  final ValueChanged<Comune>? onScelto;

  @override
  Widget build(BuildContext context) {
    final evidenziata = AutocompleteHighlightedOption.of(context);
    return Material(
      elevation: 4,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 280),
        child: ListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: comuni.length,
          itemBuilder: (context, i) => Builder(
            builder: (context) {
              if (i == evidenziata) {
                SchedulerBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) {
                    Scrollable.ensureVisible(context, alignment: 0.5);
                  }
                });
              }
              final comune = comuni[i];
              return ListTile(
                selected: i == evidenziata,
                selectedTileColor: Theme.of(context)
                    .colorScheme
                    .secondaryContainer,
                title: Text('${comune.nome} (${comune.codiceCatastale})'),
                onTap: onScelto == null ? null : () => onScelto!(comune),
              );
            },
          ),
        ),
      ),
    );
  }
}
