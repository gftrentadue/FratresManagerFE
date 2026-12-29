import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/data_api.dart';
import '../../../core/api/invio_scrittura.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/campo_data.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../../core/navigazione/modulo_aperto.dart';
import '../../../core/navigazione/voci_menu.dart';
import '../../utenze/dominio/utenza.dart' show controllaNomeUtenza;
import '../dati/lettura_scheda.dart';
import '../dati/repository_donatori.dart';
import '../dominio/elenchi.dart';
import '../dominio/nuovo_donatore.dart';
import '../dominio/testi_scheda.dart';
import 'campo_comune.dart';
import 'campo_giorni_preferiti.dart';

/// Le larghezze dei campi; vanno a capo dove non ci stanno.
const _largo = 360.0;
const _medio = 240.0;
const _stretto = 160.0;

const _abbandono = ModuloDaConfermare(
  titolo: 'Abbandonare l\'inserimento?',
  testo: 'La scheda non è stata creata: i dati scritti andranno persi.',
);

const _abbandonoIncerto = ModuloDaConfermare(
  titolo: 'Non so se la scheda è stata creata',
  testo:
      'Prima di inserire di nuovo questo donatore, cercalo: potrebbe già '
      'esserci.',
);

/// «Nuovo donatore» (DFE-81, DFE-83, DFE-84): una pagina con gli stessi gruppi
/// della scheda. Obbligatori solo cognome, nome e codice fiscale.
///
/// I dati restano solo in questa pagina: spariscono con lei.
class PaginaNuovoDonatore extends ConsumerStatefulWidget {
  const PaginaNuovoDonatore({super.key});

  @override
  ConsumerState<PaginaNuovoDonatore> createState() => _StatoNuovoDonatore();
}

class _StatoNuovoDonatore extends ConsumerState<PaginaNuovoDonatore> {
  final _chiave = GlobalKey<FormState>();
  final _chiaveErrore = GlobalKey();

  final _cognome = TextEditingController();
  final _nome = TextEditingController();
  final _codiceFiscale = TextEditingController();
  final _dataNascita = TextEditingController();
  final _comuneNascita = TextEditingController();
  final _indirizzo = TextEditingController();
  final _civico = TextEditingController();
  final _cap = TextEditingController();
  final _comuneResidenza = TextEditingController();
  final _telefono = TextEditingController();
  final _telefono2 = TextEditingController();
  final _email = TextEditingController();
  final _consensoPrivacy = TextEditingController();
  final _preferenze = TextEditingController();
  final _note = TextEditingController();

  late final List<TextEditingController> _campi = [
    _cognome,
    _nome,
    _codiceFiscale,
    _dataNascita,
    _comuneNascita,
    _indirizzo,
    _civico,
    _cap,
    _comuneResidenza,
    _telefono,
    _telefono2,
    _email,
    _consensoPrivacy,
    _preferenze,
    _note,
  ];

  Comune? _comune;
  String? _sesso;
  String? _gruppo;
  String? _fattore;
  bool? _etaFertile;
  int _giorni = 0;

  late final InvioScrittura _invio;
  late final ModuloAperto _modulo;

  /// Il corpo del primo invio: «Riprova» manda lo stesso.
  Map<String, Object?>? _inviato;

  /// La scheda c'è: lasciando la pagina non si perde niente.
  bool _creata = false;

  /// Vero dopo un «Crea» con dati non validi: solo da lì i campi si controllano
  /// mentre si scrive (DFE-73).
  bool _controllaMentreScrive = false;

  @override
  void initState() {
    super.initState();
    _invio = InvioScrittura(
      ref.read(servizioScritturaProvider).nuovaOperazione,
      // Una creazione non ha versione: non succede.
      messaggioModificato: '',
    );
    _modulo = ref.read(moduloApertoProvider)..registra(_statoModulo);
  }

  @override
  void dispose() {
    _modulo.togli(_statoModulo);
    for (final campo in _campi) {
      campo.dispose();
    }
    super.dispose();
  }

  bool get _compilato =>
      _campi.any((campo) => campo.text.trim().isNotEmpty) ||
      _sesso != null ||
      _gruppo != null ||
      _fattore != null ||
      _etaFertile != null ||
      _giorni != 0;

  StatoModulo _statoModulo() {
    if (_creata) return const ModuloPulito();
    if (_invio.inCorso) return const ModuloInInvio();
    if (_invio.esitoIncerto) return _abbandonoIncerto;
    return _compilato ? _abbandono : const ModuloPulito();
  }

  /// Da chiamare a modulo convalidato: le date sono scritte bene.
  Map<String, Object?> _corpo() => corpoNuovoDonatore(
    cognome: _cognome.text,
    nome: _nome.text,
    codiceFiscale: _codiceFiscale.text,
    sesso: _sesso,
    dataNascita: leggiGiornoScritto(_dataNascita.text),
    luogoNascitaCodice: _comune?.codiceCatastale,
    indirizzo: _indirizzo.text,
    civico: _civico.text,
    cap: _cap.text,
    comuneResidenza: _comuneResidenza.text,
    telefono: _telefono.text,
    telefono2: _telefono2.text,
    email: _email.text,
    consensoPrivacyIl: leggiGiornoScritto(_consensoPrivacy.text),
    gruppoSanguigno: _gruppo,
    fattoreRh: _fattore,
    etaFertile: etaFertileDaInviare(
      _etaFertile,
      _etaDonna(Giorno.daData(DateTime.now())),
    ),
    giorniPreferiti: _giorni,
    preferenzeContatto: _preferenze.text,
    note: _note.text,
  );

  /// Dalla data di nascita scritta fin qui: finché non si legge, non c'è.
  EtaDonna _etaDonna(Giorno oggi) {
    Giorno? nascita;
    try {
      nascita = leggiGiornoScritto(_dataNascita.text);
    } on FormatException {
      nascita = null;
    }
    return etaDonna(nascita, oggi);
  }

  /// «Età fertile» (DFE-91). Sotto il limite il campo mostra il «sì» che il
  /// Server metterà, senza la voce vuota: vuoto non può restare.
  Widget _campoEtaFertile(Giorno oggi, {required bool bloccato}) {
    final eta = _etaDonna(oggi);
    final sotto = eta == EtaDonna.sottoIlLimite;
    return _scelta<bool>(
      etichetta: 'Età fertile',
      valore: sotto ? _etaFertile ?? true : _etaFertile,
      voci: const {true: 'Sì', false: 'No'},
      vuoto: sotto ? null : 'Non indicata',
      aiuto: messaggioEtaFertile(_etaFertile, eta),
      larghezza: _largo,
      onChanged: bloccato
          ? null
          : (scelta) => setState(
              // Sotto il limite il «sì» è quello già mostrato: non è una scelta.
              () => _etaFertile = etaFertileDaInviare(scelta, eta),
            ),
    );
  }

  /// Porta [contesto] in vista, dopo che la pagina si è ridisegnata.
  void _mostra(BuildContext? Function() contesto) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final dove = contesto();
      if (dove == null || !dove.mounted) return;
      Scrollable.ensureVisible(
        dove,
        alignment: 0.2,
        duration: const Duration(milliseconds: 200),
      );
    });
  }

  Future<void> _crea() async {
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
      _inviato = _corpo();
    }
    final repository = ref.read(repositoryDonatoriProvider);
    final corpo = _inviato!;

    final invio = _invio.invia(
      (operazione, _) => repository.crea(operazione, corpo),
    );
    setState(() {});
    final risposta = await invio;
    if (!mounted) return;
    if (risposta != null) {
      _creata = true;
      final matricola = risposta.dati['matricola'];
      context.go(
        percorsoScheda(risposta.id),
        extra: matricola is int ? matricola : null,
      );
      return;
    }
    setState(() {});
    _mostra(() => _chiaveErrore.currentContext);
  }

  Widget _testo(
    TextEditingController controller,
    String etichetta, {
    required bool abilitato,
    double larghezza = _largo,
    int? massimo,
    String? Function(String?)? controlla,
    bool primo = false,
  }) => SizedBox(
    width: larghezza,
    child: TextFormField(
      controller: controller,
      enabled: abilitato,
      autofocus: primo,
      textInputAction: TextInputAction.next,
      inputFormatters: [
        if (massimo != null) LengthLimitingTextInputFormatter(massimo),
      ],
      decoration: InputDecoration(labelText: etichetta, errorMaxLines: 3),
      validator: controlla,
    ),
  );

  /// Un elenco a discesa. La voce [vuoto] vale «non inviare»; con `null` non
  /// c'è.
  Widget _scelta<T extends Object>({
    required String etichetta,
    required T? valore,
    required Map<T, String> voci,
    required ValueChanged<T?>? onChanged,
    String? vuoto = 'Non indicato',
    String? aiuto,
    double larghezza = _medio,
  }) => SizedBox(
    key: ValueKey(etichetta),
    width: larghezza,
    child: DropdownButtonFormField<T?>(
      initialValue: valore,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: etichetta,
        helperText: aiuto,
        helperMaxLines: 3,
      ),
      items: [
        if (vuoto != null) DropdownMenuItem<T?>(child: Text(vuoto)),
        for (final MapEntry(key: chiave, value: testo) in voci.entries)
          DropdownMenuItem<T?>(value: chiave, child: Text(testo)),
      ],
      onChanged: onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bloccato = _invio.operazioneAperta || _invio.inCorso;
    final libero = !bloccato;
    final errore = _invio.errore;
    final esistente = idSchedaStessoCodice(errore);
    final oggi = Giorno.daData(DateTime.now());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      // Tutti i campi sono costruiti, anche fuori vista: «Crea» li controlla
      // tutti.
      child: Form(
        key: _chiave,
        autovalidateMode: _controllaMentreScrive
            ? AutovalidateMode.always
            : AutovalidateMode.disabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: _invio.inCorso
                  ? null
                  : () => context.go(percorsoDonatori),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Indietro'),
            ),
            const SizedBox(height: 16),
            Text('Nuovo donatore', style: tema.textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text('Obbligatori: cognome, nome e codice fiscale.'),
            _Sezione(
              titolo: 'Anagrafica',
              campi: [
                _testo(
                  _cognome,
                  'Cognome',
                  abilitato: libero,
                  primo: true,
                  controlla: (v) => controllaNomeUtenza(v, campo: 'cognome'),
                ),
                _testo(
                  _nome,
                  'Nome',
                  abilitato: libero,
                  controlla: (v) => controllaNomeUtenza(v, campo: 'nome'),
                ),
                _testo(
                  _codiceFiscale,
                  'Codice fiscale',
                  abilitato: libero,
                  massimo: Lunghezze.codiceFiscale,
                  controlla: controllaCodiceFiscale,
                ),
                _scelta<String>(
                  etichetta: 'Sesso',
                  valore: _sesso,
                  voci: {
                    for (final s in const ['M', 'F']) s: testoSesso(s),
                  },
                  onChanged: bloccato
                      ? null
                      : (scelto) => setState(() {
                          _sesso = scelto;
                          // Vale solo per le donne.
                          if (scelto != 'F') _etaFertile = null;
                        }),
                ),
                SizedBox(
                  width: _medio,
                  child: CampoData(
                    controller: _dataNascita,
                    etichetta: 'Data di nascita',
                    ultimo: oggi,
                    abilitato: libero,
                    // «Età fertile» dipende dall'età.
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  width: _largo,
                  child: CampoComune(
                    controller: _comuneNascita,
                    etichetta: 'Comune di nascita',
                    scelto: _comune,
                    onScelto: (comune) => setState(() => _comune = comune),
                    abilitato: libero,
                  ),
                ),
              ],
            ),
            _Sezione(
              titolo: 'Recapiti',
              campi: [
                _testo(
                  _indirizzo,
                  'Indirizzo',
                  abilitato: libero,
                  massimo: Lunghezze.indirizzo,
                ),
                _testo(
                  _civico,
                  'Civico',
                  abilitato: libero,
                  larghezza: _stretto,
                  massimo: Lunghezze.civico,
                ),
                _testo(
                  _cap,
                  'CAP',
                  abilitato: libero,
                  larghezza: _stretto,
                  massimo: Lunghezze.cap,
                ),
                SizedBox(
                  width: _largo,
                  child: CampoComune(
                    controller: _comuneResidenza,
                    etichetta: 'Comune di residenza',
                    abilitato: libero,
                  ),
                ),
                _testo(
                  _telefono,
                  'Telefono',
                  abilitato: libero,
                  larghezza: _medio,
                  massimo: Lunghezze.telefono,
                ),
                _testo(
                  _telefono2,
                  'Secondo telefono',
                  abilitato: libero,
                  larghezza: _medio,
                  massimo: Lunghezze.telefono,
                ),
                _testo(
                  _email,
                  'Email',
                  abilitato: libero,
                  massimo: Lunghezze.email,
                  controlla: controllaEmail,
                ),
                SizedBox(
                  width: _largo,
                  child: CampoData(
                    controller: _consensoPrivacy,
                    etichetta: 'Data del consenso privacy',
                    abilitato: libero,
                  ),
                ),
              ],
            ),
            _Sezione(
              titolo: 'Dati sanitari e preferenze',
              campi: [
                _scelta<String>(
                  etichetta: 'Gruppo sanguigno',
                  valore: _gruppo,
                  voci: {
                    for (final g in const ['A', 'B', 'AB', '0']) g: g,
                  },
                  onChanged: bloccato
                      ? null
                      : (scelto) => setState(() => _gruppo = scelto),
                ),
                _scelta<String>(
                  etichetta: 'Fattore RH',
                  valore: _fattore,
                  voci: {
                    for (final f in const ['+', '-']) f: testoFattoreRh(f),
                  },
                  onChanged: bloccato
                      ? null
                      : (scelto) => setState(() => _fattore = scelto),
                ),
                if (_sesso == 'F') _campoEtaFertile(oggi, bloccato: bloccato),
              ],
              sotto: [
                CampoGiorniPreferiti(
                  maschera: _giorni,
                  onChanged: bloccato
                      ? null
                      : (maschera) => setState(() => _giorni = maschera),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 736),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _preferenze,
                        enabled: libero,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            Lunghezze.preferenze,
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Preferenze di contatto',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _note,
                        enabled: libero,
                        minLines: 3,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: 'Note',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (errore != null) ...[
              KeyedSubtree(
                key: _chiaveErrore,
                child: RiquadroMessaggio(
                  testo: _invio.esitoIncerto
                      ? '${errore.messaggio} Non so se la scheda è stata '
                            'creata: «Riprova» la invia di nuovo senza '
                            'duplicarla.'
                      : errore.messaggio,
                ),
              ),
              const SizedBox(height: 12),
              if (esistente != null) ...[
                OutlinedButton(
                  onPressed: () => context.go(percorsoScheda(esistente)),
                  child: const Text('Apri la scheda'),
                ),
                const SizedBox(height: 12),
              ],
            ],
            SizedBox(
              height: 4,
              child: _invio.inCorso ? const LinearProgressIndicator() : null,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _invio.inCorso ? null : _crea,
              child: Text(_invio.esitoIncerto ? 'Riprova' : 'Crea'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un gruppo di campi con il suo titolo, come le sezioni della scheda.
class _Sezione extends StatelessWidget {
  const _Sezione({
    required this.titolo,
    required this.campi,
    this.sotto = const [],
  });

  final String titolo;

  /// Affiancati, a capo dove non ci stanno.
  final List<Widget> campi;

  /// Uno sotto l'altro, dopo i campi.
  final List<Widget> sotto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(titolo, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: 16),
        Wrap(spacing: 16, runSpacing: 16, children: campi),
        if (sotto.isNotEmpty) const SizedBox(height: 16),
        ...sotto,
      ],
    ),
  );
}
