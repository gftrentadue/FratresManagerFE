/// Le finestre di «Modifica», una per sezione della scheda (DFE-81, DFE-83,
/// DFE-84): ognuna ha i soli campi della sua sezione e invia solo quelli
/// cambiati.
library;

import 'package:material_ui/material_ui.dart';

import '../../../core/api/data_api.dart';
import '../../../core/interfaccia/campo_data.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../utenze/dominio/utenza.dart' show controllaNomeUtenza;
import '../dominio/elenchi.dart';
import '../dominio/modifica_donatore.dart';
import '../dominio/nuovo_donatore.dart';
import '../dominio/scheda.dart';
import '../dominio/testi_scheda.dart';
import 'campi_donatore.dart';
import 'campo_comune.dart';
import 'campo_giorni_preferiti.dart';
import 'finestra_scheda.dart';

const _fatto = 'Scheda modificata.';

/// Le voci di un elenco fisso, più il valore salvato se il client non lo
/// conosce: senza, l'elenco a discesa non potrebbe mostrarlo.
Map<String, String> _voci(
  Iterable<String> valori,
  String? salvato,
  String Function(String) testo,
) => {
  for (final valore in {...valori, ?salvato}) valore: testo(valore),
};

String _giornoScritto(Giorno? giorno) =>
    giorno == null ? '' : testoGiorno(giorno);

class FinestraAnagrafica extends StatefulWidget {
  const FinestraAnagrafica(this.scheda, {super.key});

  final Scheda scheda;

  @override
  State<FinestraAnagrafica> createState() => _StatoFinestraAnagrafica();
}

class _StatoFinestraAnagrafica extends State<FinestraAnagrafica> {
  Scheda get _scheda => widget.scheda;

  late final _cognome = TextEditingController(text: _scheda.cognome);
  late final _nome = TextEditingController(text: _scheda.nome);
  late final _codiceFiscale = TextEditingController(
    text: _scheda.codiceFiscale ?? '',
  );
  late final _dataNascita = TextEditingController(
    text: _giornoScritto(_scheda.dataNascita),
  );
  late Comune? _comune = switch (_scheda.luogoNascitaCodice) {
    null => null,
    final codice => Comune(
      codiceCatastale: codice,
      nome: _scheda.luogoNascita ?? codice,
    ),
  };
  late final _comuneNascita = TextEditingController(text: _comune?.nome ?? '');
  late String? _sesso = _scheda.sesso;

  @override
  void dispose() {
    _cognome.dispose();
    _nome.dispose();
    _codiceFiscale.dispose();
    _dataNascita.dispose();
    _comuneNascita.dispose();
    super.dispose();
  }

  Map<String, Object?> _cambiati() => soloCambiati(valoriAnagrafica(_scheda), {
    'cognome': testoPerApi(_cognome.text),
    'nome': testoPerApi(_nome.text),
    'sesso': _sesso,
    'data_nascita': giornoPerApi(_dataNascita.text),
    'luogo_nascita_codice': comunePerApi(_comune, _comuneNascita.text),
    'codice_fiscale': codicePerApi(_codiceFiscale.text),
  });

  /// Un nome salvato si controlla solo se cambia.
  String? _controllaNome(String? testo, String salvato, String campo) =>
      testoPerApi(testo) == testoPerApi(salvato)
      ? null
      : controllaNomeUtenza(testo, campo: campo);

  void _aggiorna() => setState(() {});

  @override
  Widget build(BuildContext context) {
    // Il Server svuota l'età fertile di chi non è più donna (6.2).
    final siSvuota =
        _scheda.sesso == 'F' && _sesso != 'F' && _scheda.etaFertile != null;
    final testoAccess = _scheda.luogoNascitaCodice == null
        ? _scheda.luogoNascitaTesto
        : null;

    return FinestraScheda(
      titolo: 'Modifica anagrafica',
      scheda: _scheda,
      cambiati: _cambiati,
      fatto: _fatto,
      campi: (bloccato) => [
        CampoTesto(
          controller: _cognome,
          etichetta: 'Cognome',
          abilitato: !bloccato,
          primo: true,
          controlla: (v) => _controllaNome(v, _scheda.cognome, 'cognome'),
          onChanged: (_) => _aggiorna(),
        ),
        CampoTesto(
          controller: _nome,
          etichetta: 'Nome',
          abilitato: !bloccato,
          controlla: (v) => _controllaNome(v, _scheda.nome, 'nome'),
          onChanged: (_) => _aggiorna(),
        ),
        CampoScelta<String>(
          etichetta: 'Sesso',
          valore: _sesso,
          voci: _voci(const ['M', 'F'], _scheda.sesso, testoSesso),
          onChanged: bloccato
              ? null
              : (scelto) => setState(() => _sesso = scelto),
        ),
        // Un riquadro e non il testo sotto il campo, che passa inosservato:
        // rimettendo «Femmina» i due dati non tornano.
        if (siSvuota)
          const RiquadroMessaggio(
            testo: '«Età fertile» e la data della sua verifica si svuotano.',
            errore: false,
          ),
        CampoData(
          controller: _dataNascita,
          etichetta: 'Data di nascita',
          ultimo: Giorno.daData(DateTime.now()),
          abilitato: !bloccato,
          onChanged: (_) => _aggiorna(),
        ),
        CampoComune(
          controller: _comuneNascita,
          etichetta: 'Comune di nascita',
          scelto: _comune,
          onScelto: (comune) => setState(() => _comune = comune),
          onChanged: _aggiorna,
          abilitato: !bloccato,
        ),
        // Il testo di Access resta finché non si sceglie un comune (DFE-84).
        if (testoAccess != null && _comune == null)
          Text('Luogo di nascita nell\'archivio di Access: $testoAccess'),
        CampoTesto(
          controller: _codiceFiscale,
          etichetta: 'Codice fiscale',
          abilitato: !bloccato,
          massimo: Lunghezze.codiceFiscale,
          controlla: (v) => controllaCodiceModificato(v, _scheda.codiceFiscale),
          onChanged: (_) => _aggiorna(),
        ),
      ],
    );
  }
}

class FinestraRecapiti extends StatefulWidget {
  const FinestraRecapiti(this.scheda, {super.key});

  final Scheda scheda;

  @override
  State<FinestraRecapiti> createState() => _StatoFinestraRecapiti();
}

class _StatoFinestraRecapiti extends State<FinestraRecapiti> {
  Scheda get _scheda => widget.scheda;

  TextEditingController _con(String? testo) =>
      TextEditingController(text: testo ?? '');

  late final _indirizzo = _con(_scheda.indirizzo);
  late final _civico = _con(_scheda.civico);
  late final _cap = _con(_scheda.cap);
  late final _comuneResidenza = _con(_scheda.comuneResidenza);
  late final _telefono = _con(_scheda.telefono);
  late final _telefono2 = _con(_scheda.telefono2);
  late final _email = _con(_scheda.email);
  late final _consensoPrivacy = _con(_giornoScritto(_scheda.consensoPrivacyIl));

  @override
  void dispose() {
    for (final campo in [
      _indirizzo,
      _civico,
      _cap,
      _comuneResidenza,
      _telefono,
      _telefono2,
      _email,
      _consensoPrivacy,
    ]) {
      campo.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _cambiati() => soloCambiati(valoriRecapiti(_scheda), {
    'indirizzo': testoPerApi(_indirizzo.text),
    'civico': testoPerApi(_civico.text),
    'cap': testoPerApi(_cap.text),
    'comune_residenza': testoPerApi(_comuneResidenza.text),
    'telefono': testoPerApi(_telefono.text),
    'telefono_2': testoPerApi(_telefono2.text),
    'email': testoPerApi(_email.text),
    'consenso_privacy_il': giornoPerApi(_consensoPrivacy.text),
  });

  void _aggiorna() => setState(() {});

  Widget _testo(
    TextEditingController controller,
    String etichetta,
    int massimo, {
    required bool bloccato,
    bool primo = false,
    String? Function(String?)? controlla,
  }) => CampoTesto(
    controller: controller,
    etichetta: etichetta,
    massimo: massimo,
    abilitato: !bloccato,
    primo: primo,
    controlla: controlla,
    onChanged: (_) => _aggiorna(),
  );

  @override
  Widget build(BuildContext context) => FinestraScheda(
    titolo: 'Modifica recapiti',
    scheda: _scheda,
    cambiati: _cambiati,
    fatto: _fatto,
    campi: (bloccato) => [
      _testo(
        _indirizzo,
        'Indirizzo',
        Lunghezze.indirizzo,
        bloccato: bloccato,
        primo: true,
      ),
      _testo(_civico, 'Civico', Lunghezze.civico, bloccato: bloccato),
      _testo(_cap, 'CAP', Lunghezze.cap, bloccato: bloccato),
      CampoComune(
        controller: _comuneResidenza,
        etichetta: 'Comune di residenza',
        onChanged: _aggiorna,
        abilitato: !bloccato,
      ),
      _testo(_telefono, 'Telefono', Lunghezze.telefono, bloccato: bloccato),
      _testo(
        _telefono2,
        'Secondo telefono',
        Lunghezze.telefono,
        bloccato: bloccato,
      ),
      _testo(
        _email,
        'Email',
        Lunghezze.email,
        bloccato: bloccato,
        controlla: (v) => testoPerApi(v) == testoPerApi(_scheda.email)
            ? null
            : controllaEmail(v),
      ),
      CampoData(
        controller: _consensoPrivacy,
        etichetta: 'Data del consenso privacy',
        abilitato: !bloccato,
        onChanged: (_) => _aggiorna(),
      ),
    ],
  );
}

class FinestraSanitari extends StatefulWidget {
  const FinestraSanitari(this.scheda, {super.key});

  final Scheda scheda;

  @override
  State<FinestraSanitari> createState() => _StatoFinestraSanitari();
}

class _StatoFinestraSanitari extends State<FinestraSanitari> {
  Scheda get _scheda => widget.scheda;

  late String? _gruppo = _scheda.gruppoSanguigno;
  late String? _fattore = _scheda.fattoreRh;
  late int _giorni = _scheda.giorniPreferiti ?? 0;
  late final _preferenze = TextEditingController(
    text: _scheda.preferenzeContatto ?? '',
  );
  late final _note = TextEditingController(text: _scheda.note ?? '');

  @override
  void dispose() {
    _preferenze.dispose();
    _note.dispose();
    super.dispose();
  }

  Map<String, Object?> _cambiati() => soloCambiati(valoriSanitari(_scheda), {
    'gruppo_sanguigno': _gruppo,
    'fattore_rh': _fattore,
    'giorni_preferiti': giorniPerApi(_giorni),
    'preferenze_contatto': testoPerApi(_preferenze.text),
    'note': testoPerApi(_note.text),
  });

  @override
  Widget build(BuildContext context) => FinestraScheda(
    titolo: 'Modifica dati sanitari e preferenze',
    scheda: _scheda,
    cambiati: _cambiati,
    fatto: _fatto,
    campi: (bloccato) => [
      CampoScelta<String>(
        etichetta: 'Gruppo sanguigno',
        valore: _gruppo,
        voci: _voci(
          const ['A', 'B', 'AB', '0'],
          _scheda.gruppoSanguigno,
          (g) => g,
        ),
        onChanged: bloccato
            ? null
            : (scelto) => setState(() => _gruppo = scelto),
      ),
      CampoScelta<String>(
        etichetta: 'Fattore RH',
        valore: _fattore,
        voci: _voci(const ['+', '-'], _scheda.fattoreRh, testoFattoreRh),
        onChanged: bloccato
            ? null
            : (scelto) => setState(() => _fattore = scelto),
      ),
      CampoGiorniPreferiti(
        maschera: _giorni,
        onChanged: bloccato
            ? null
            : (maschera) => setState(() => _giorni = maschera),
      ),
      CampoTesto(
        controller: _preferenze,
        etichetta: 'Preferenze di contatto',
        massimo: Lunghezze.preferenze,
        abilitato: !bloccato,
        onChanged: (_) => setState(() {}),
      ),
      TextFormField(
        controller: _note,
        enabled: !bloccato,
        minLines: 3,
        maxLines: 6,
        decoration: const InputDecoration(
          labelText: 'Note',
          alignLabelWithHint: true,
        ),
        onChanged: (_) => setState(() {}),
      ),
    ],
  );
}
