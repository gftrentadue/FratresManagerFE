import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/data_api.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/segno.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../../core/navigazione/voci_menu.dart';
import '../dati/lettura_scheda.dart';
import '../dominio/ricerca.dart';
import '../dominio/scheda.dart';
import '../dominio/testi_scheda.dart';
import 'esito_scheda.dart';
import 'finestre_azioni.dart';
import 'finestre_modifica.dart';

/// Ciò che si scrive dove un campo non ha un valore.
const _vuoto = '—';

/// La scheda di un donatore (DFE-80): una pagina che scorre, con
/// l'intestazione e le sezioni. Si legge; si modifica da finestre, una per
/// sezione o per azione (DFE-81, DFE-82).
class PaginaScheda extends ConsumerStatefulWidget {
  const PaginaScheda({super.key, required this.id, this.matricolaAssegnata});

  final String id;

  /// La matricola appena assegnata, arrivando da «Nuovo donatore» (DFE-81).
  final int? matricolaAssegnata;

  @override
  ConsumerState<PaginaScheda> createState() => _StatoPaginaScheda();
}

class _StatoPaginaScheda extends ConsumerState<PaginaScheda> {
  /// Che cosa è successo nell'ultima finestra di scrittura.
  EsitoScheda? _esito;
  final _chiaveEsito = GlobalKey();

  /// Apre [finestra]; alla chiusura mostra l'esito e rilegge la scheda.
  Future<void> _apri(Widget finestra) async {
    // L'esito di prima non vale per ciò che si sta per fare: se si annulla,
    // «Scheda modificata.» a video direbbe che la modifica è passata.
    setState(() => _esito = null);
    final esito = await showDialog<EsitoScheda>(
      context: context,
      builder: (_) => finestra,
    );
    if (esito == null || !mounted) return;
    if (esito.apriScheda case final altra?) {
      context.go(percorsoScheda(altra));
      return;
    }
    final lettura = ref.read(letturaSchedaProvider(widget.id).notifier).leggi();
    setState(() => _esito = esito);
    // La pagina è lunga: un avviso o un errore si portano in vista.
    if (esito.daLeggere) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final dove = _chiaveEsito.currentContext;
        if (dove != null && dove.mounted) Scrollable.ensureVisible(dove);
      });
    }
    await lettura;
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    final stato = ref.watch(letturaSchedaProvider(id));
    final ruolo = ref.watch(sessioneProvider.select((s) => s?.ruolo));
    final tema = Theme.of(context);
    final scheda = stato.scheda;
    final errore = stato.errore;
    final resta = idSchedaCheResta(errore);
    void leggi() {
      setState(() => _esito = null);
      ref.read(letturaSchedaProvider(id).notifier).leggi();
    }

    // Il permesso lo decide il menu, in un posto solo.
    final vedeRegistro =
        ruolo != null && percorsoPermesso(ruolo, percorsoRegistro);
    // Si scrive solo su ciò che si è appena letto bene: dopo una rilettura
    // fallita i dati sullo schermo possono essere vecchi. Un'anonimizzata è di
    // sola lettura.
    final modificabile =
        scheda != null &&
        !stato.inLettura &&
        errore == null &&
        !scheda.anonimizzata;
    VoidCallback? apre(Widget Function(Scheda) finestra) =>
        modificabile ? () => _apri(finestra(scheda)) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              OutlinedButton.icon(
                onPressed: () => context.go(percorsoDonatori),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Indietro'),
              ),
              OutlinedButton.icon(
                onPressed: stato.inLettura ? null : leggi,
                icon: const Icon(Icons.refresh),
                label: const Text('Aggiorna'),
              ),
              if (vedeRegistro && scheda != null)
                OutlinedButton.icon(
                  onPressed: () => context.go(
                    percorsoRegistroRiga(
                      tabella: 'donatore',
                      idRiga: scheda.id,
                    ),
                  ),
                  icon: const Icon(Icons.history),
                  label: const Text('Modifiche nel registro'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 4,
            child: stato.inLettura ? const LinearProgressIndicator() : null,
          ),
          const SizedBox(height: 8),
          // Subito, anche se la scheda non si è ancora letta: il numero va
          // detto al donatore.
          if (widget.matricolaAssegnata case final matricola?) ...[
            RiquadroMessaggio(
              testo: 'Matricola assegnata: $matricola',
              errore: false,
            ),
            const SizedBox(height: 8),
          ],
          if (_esito case final esito?)
            KeyedSubtree(
              key: _chiaveEsito,
              child: _Esito(esito, erroreLettura: errore?.messaggio),
            ),
          if (scheda == null)
            Text('Scheda del donatore', style: tema.textTheme.headlineSmall),
          if (errore != null) ...[
            const SizedBox(height: 8),
            RiquadroMessaggio(testo: errore.messaggio),
            const SizedBox(height: 8),
            if (resta != null)
              FilledButton(
                onPressed: () => context.go(percorsoScheda(resta)),
                child: const Text('Apri la scheda'),
              )
            else
              OutlinedButton(
                onPressed: stato.inLettura ? null : leggi,
                child: const Text('Riprova'),
              ),
            if (scheda != null) ...[
              const SizedBox(height: 8),
              const Text(
                'I dati qui sotto sono dell\'ultima lettura riuscita.',
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (scheda != null) ...[
            _Intestazione(
              scheda,
              cambiaStato: apre(FinestraStato.new),
              togliTelefono: apre(
                (s) =>
                    FinestraTogliSegno(s, SegnoDaTogliere.telefonoDaVerificare),
              ),
              togliRivedere: apre(
                (s) => FinestraTogliSegno(s, SegnoDaTogliere.daRivedere),
              ),
            ),
            _Anagrafica(scheda, modifica: apre(FinestraAnagrafica.new)),
            _Recapiti(scheda, modifica: apre(FinestraRecapiti.new)),
            _DatiSanitari(
              scheda,
              modifica: apre(FinestraSanitari.new),
              verificaEta: apre(FinestraEtaFertile.new),
            ),
            _Consensi(scheda.consensi),
            _Periodi(scheda.periodi, scheda.oggi),
            _Donazioni(scheda.donazioni),
            _Avvisi(scheda.segnalazioni),
          ],
        ],
      ),
    );
  }
}

/// Che cosa dire dopo una finestra di scrittura.
class _Esito extends StatelessWidget {
  const _Esito(this.esito, {required this.erroreLettura});

  final EsitoScheda esito;

  /// L'errore già a video per la rilettura: non si ripete.
  final String? erroreLettura;

  @override
  Widget build(BuildContext context) {
    final errore = esito.errore;
    final messaggi = [
      if (errore != null && errore != erroreLettura) (errore, true),
      for (final testo in esito.informazioni) (testo, false),
      if (esito.conferma case final testo?) (testo, false),
    ];
    return Column(
      children: [
        for (final (testo, errore) in messaggi) ...[
          RiquadroMessaggio(testo: testo, errore: errore),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Intestazione extends StatelessWidget {
  const _Intestazione(
    this.scheda, {
    required this.cambiaStato,
    required this.togliTelefono,
    required this.togliRivedere,
  });

  final Scheda scheda;

  /// Le azioni; `null` quando non si può scrivere.
  final VoidCallback? cambiaStato;
  final VoidCallback? togliTelefono;
  final VoidCallback? togliRivedere;

  /// Di un non attivo restano solo stato e motivo: niente indisponibilità,
  /// prima data utile né idoneità (DFE-89).
  bool get _nonAttivo => scheda.statoMostrato == 'NON_ATTIVO';

  /// Lo stato mostrato e, con un periodo personale in corso, fino a quando il
  /// donatore non è disponibile (Requisiti 4.4, DFE-90).
  String _stato(Giorno oggi) {
    final stato = _statoMostrato(oggi);
    final personale = _nonAttivo
        ? null
        : fineNonDisponibilita(scheda.periodi, 'PERSONALE', oggi);
    return personale == null
        ? stato
        : '$stato, non disponibile fino al ${testoGiorno(personale)}';
  }

  String _statoMostrato(Giorno oggi) {
    final testo = testoStatoDonatore(scheda.statoMostrato);
    if (scheda.statoMostrato == 'SOSPESO') {
      final fine = fineNonDisponibilita(scheda.periodi, 'SANITARIO', oggi);
      return fine == null ? testo : '$testo fino al ${testoGiorno(fine)}';
    }
    final motivo = scheda.motivoNonAttivo;
    if (scheda.statoMostrato == 'NON_ATTIVO' && motivo != null) {
      return '$testo: ${testoMotivoNonAttivo(motivo)}';
    }
    return testo;
  }

  String _primaData() {
    final data = scheda.primaDataUtile;
    return data == null
        ? testoNessunaData(scheda.motivoNessunaData)
        : testoGiorno(data);
  }

  String _idoneoOggi() => switch (scheda.idoneoOggi) {
    null => 'Non calcolabile',
    true => 'Sì',
    false when scheda.fermaOggi.isEmpty => 'No',
    false => 'No: ${scheda.fermaOggi.map(testoControllo).join(', ')}',
  };

  @override
  Widget build(BuildContext context) {
    final anonimizzata = scheda.anonimizzatoIl;
    final segni = [
      if (scheda.segno65Anni) '65 anni',
      if (scheda.dataNascitaMancante) 'data di nascita mancante',
      if (scheda.telefonoDaVerificare) 'telefono da verificare',
      if (scheda.etaFertileDaVerificare) 'età fertile da verificare',
      if (scheda.benemerito) 'benemerito',
      if (scheda.daRivedere case final testo?) 'da rivedere: $testo',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            scheda.cognomeNome,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 4),
        Text('Matricola ${scheda.matricola}'),
        if (anonimizzata != null) ...[
          const SizedBox(height: 8),
          RiquadroMessaggio(
            testo:
                'Scheda anonimizzata il ${testoData(anonimizzata)}: '
                'si può solo leggere.',
            errore: false,
          ),
        ],
        if (segni.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [for (final segno in segni) Segno(segno)],
          ),
        ],
        const SizedBox(height: 8),
        _Campo('Stato', _stato(scheda.oggi)),
        if (!_nonAttivo) ...[
          _Campo('Prima data utile (sangue intero)', _primaData()),
          _Campo('Idoneo oggi (sangue intero)', _idoneoOggi()),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton(
              onPressed: cambiaStato,
              child: const Text('Cambia stato'),
            ),
            if (scheda.telefonoDaVerificare)
              OutlinedButton(
                onPressed: togliTelefono,
                child: const Text('Togli il segno «telefono da verificare»'),
              ),
            if (scheda.daRivedere != null)
              OutlinedButton(
                onPressed: togliRivedere,
                child: const Text('Togli il segno «da rivedere»'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Il pulsante «Modifica» di una sezione.
Widget _pulsanteModifica(String sezione, VoidCallback? modifica) =>
    OutlinedButton.icon(
      key: ValueKey('modifica-$sezione'),
      onPressed: modifica,
      icon: const Icon(Icons.edit),
      label: const Text('Modifica'),
    );

class _Anagrafica extends StatelessWidget {
  const _Anagrafica(this.scheda, {required this.modifica});

  final Scheda scheda;
  final VoidCallback? modifica;

  @override
  Widget build(BuildContext context) {
    final nascita = scheda.dataNascita;
    final sesso = scheda.sesso;
    return _Sezione(
      'Anagrafica',
      [
        _Campo('Cognome', scheda.cognome),
        _Campo('Nome', scheda.nome),
        _Campo('Sesso', sesso == null ? null : testoSesso(sesso)),
        // Anonimizzata, della nascita resta solo l'anno: il giorno salvato non
        // è quello vero (7.8).
        if (scheda.anonimizzata)
          _Campo('Anno di nascita', nascita == null ? null : '${nascita.anno}')
        else
          _Campo(
            'Data di nascita',
            nascita == null ? null : testoGiorno(nascita),
          ),
        _Campo(
          'Luogo di nascita',
          scheda.luogoNascita ??
              scheda.luogoNascitaTesto ??
              scheda.luogoNascitaCodice,
        ),
        _Campo('Codice fiscale', scheda.codiceFiscale),
      ],
      azioni: [_pulsanteModifica('anagrafica', modifica)],
    );
  }
}

class _Recapiti extends StatelessWidget {
  const _Recapiti(this.scheda, {required this.modifica});

  final Scheda scheda;
  final VoidCallback? modifica;

  @override
  Widget build(BuildContext context) {
    final via = [?scheda.indirizzo, ?scheda.civico].join(', ');
    final privacy = scheda.consensoPrivacyIl;
    return _Sezione(
      'Recapiti',
      [
        _Campo('Indirizzo', via),
        _Campo('CAP', scheda.cap),
        _Campo('Comune di residenza', scheda.comuneResidenza),
        _Campo('Telefono', scheda.telefono),
        _Campo('Secondo telefono', scheda.telefono2),
        _Campo('Email', scheda.email),
        _Campo(
          'Data del consenso privacy',
          privacy == null ? null : testoGiorno(privacy),
        ),
      ],
      azioni: [_pulsanteModifica('recapiti', modifica)],
    );
  }
}

class _DatiSanitari extends StatelessWidget {
  const _DatiSanitari(
    this.scheda, {
    required this.modifica,
    required this.verificaEta,
  });

  final Scheda scheda;
  final VoidCallback? modifica;
  final VoidCallback? verificaEta;

  @override
  Widget build(BuildContext context) {
    final rh = scheda.fattoreRh;
    final verificata = scheda.etaFertileVerificataIl;
    return _Sezione(
      'Dati sanitari e preferenze',
      [
        _Campo('Gruppo sanguigno', scheda.gruppoSanguigno),
        _Campo('Fattore RH', rh == null ? null : testoFattoreRh(rh)),
        if (scheda.sesso == 'F') ...[
          _Campo('Età fertile', switch (scheda.etaFertile) {
            null => null,
            true => 'Sì',
            false => 'No',
          }),
          _Campo(
            'Ultima verifica dell\'età fertile',
            verificata == null ? null : testoGiorno(verificata),
          ),
        ],
        _Campo(
          'Giorni preferiti',
          testoGiorniPreferiti(scheda.giorniPreferiti),
        ),
        _Campo('Preferenze di contatto', scheda.preferenzeContatto),
        _Campo('Note', scheda.note),
      ],
      azioni: [
        _pulsanteModifica('sanitari', modifica),
        if (scheda.sesso == 'F')
          OutlinedButton(
            onPressed: verificaEta,
            child: const Text('Verifica età fertile'),
          ),
      ],
    );
  }
}

/// La griglia dei consensi: un mezzo per colonna, un tipo per riga. Una casella
/// senza riga è «Non raccolto» (5.7).
class _Consensi extends StatelessWidget {
  const _Consensi(this.consensi);

  final List<ConsensoScheda> consensi;

  String _casella(String canale, String tipo) {
    for (final consenso in consensi) {
      if (consenso.canale != canale || consenso.tipo != tipo) continue;
      final il = consenso.raccoltoIl;
      final modo = consenso.modo;
      return [
        testoStatoConsenso(consenso.stato),
        if (il != null) testoGiorno(il),
        if (modo != null) testoModoConsenso(modo),
      ].join(', ');
    }
    return testoStatoConsenso('NON_RACCOLTO');
  }

  @override
  Widget build(BuildContext context) {
    // Un mezzo o un tipo nuovo del Server si aggiunge in fondo, non si perde.
    final canali = {...canaliConsenso, for (final c in consensi) c.canale};
    final tipi = {...tipiConsenso, for (final c in consensi) c.tipo};
    final titolo = Theme.of(context).textTheme.labelLarge;
    Widget cella(String testo, [TextStyle? stile]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Text(testo, style: stile),
    );
    return _Sezione('Consensi', [
      Table(
        columnWidths: const {0: FlexColumnWidth(2)},
        defaultColumnWidth: const FlexColumnWidth(3),
        border: TableBorder(
          horizontalInside: BorderSide(color: Theme.of(context).dividerColor),
        ),
        children: [
          TableRow(
            children: [
              cella('Comunicazioni', titolo),
              for (final canale in canali) cella(testoCanale(canale), titolo),
            ],
          ),
          for (final tipo in tipi)
            TableRow(
              children: [
                cella(testoTipoConsenso(tipo)),
                for (final canale in canali) cella(_casella(canale, tipo)),
              ],
            ),
        ],
      ),
    ]);
  }
}

class _Periodi extends StatelessWidget {
  const _Periodi(this.periodi, this.oggi);

  final List<PeriodoScheda> periodi;

  /// Il giorno del Server: dice quali periodi sono in corso.
  final Giorno oggi;

  @override
  Widget build(BuildContext context) {
    return _Sezione('Periodi di non disponibilità', [
      if (periodi.isEmpty)
        const Text('Nessun periodo registrato.')
      else
        _Tabella(
          titoli: const ['Dal', 'Al', 'Motivo', 'Categoria', 'Note'],
          pesi: const [2, 2, 4, 2, 3],
          righe: [
            for (final p in periodi)
              [
                Text(testoGiorno(p.dataInizio)),
                Text(testoGiorno(p.dataFine)),
                _ConSegno(p.motivo, p.inCorso(oggi) ? 'in corso' : null),
                Text(testoCategoria(p.categoria)),
                Text(p.note ?? ''),
              ],
          ],
        ),
    ]);
  }
}

class _Donazioni extends StatelessWidget {
  const _Donazioni(this.donazioni);

  final List<DonazioneScheda> donazioni;

  @override
  Widget build(BuildContext context) => _Sezione('Donazioni', [
    if (donazioni.isEmpty)
      const Text('Nessuna donazione registrata.')
    else
      _Tabella(
        titoli: const ['Data', 'Tipo', 'Struttura', 'Origine', 'Note'],
        pesi: const [2, 3, 3, 3, 4],
        righe: [
          for (final d in donazioni)
            [
              Text(testoGiorno(d.data)),
              _ConSegno(
                d.tipoDescrizione,
                d.conteggiata ? null : 'non conteggiata',
              ),
              Text(d.centro ?? _vuoto),
              Text(testoFonte(d.fonte)),
              Text(d.note ?? ''),
            ],
        ],
      ),
  ]);
}

/// Gli avvisi della scheda, gestiti e no, senza azioni: si gestiscono dal
/// pannello «Avvisi» (FE-3).
class _Avvisi extends StatelessWidget {
  const _Avvisi(this.segnalazioni);

  final List<SegnalazioneScheda> segnalazioni;

  @override
  Widget build(BuildContext context) => _Sezione('Avvisi', [
    if (segnalazioni.isEmpty)
      const Text('Nessun avviso.')
    else
      _Tabella(
        titoli: const ['Avviso', 'Creato il', 'Gestito il', 'Nota'],
        pesi: const [5, 2, 2, 3],
        righe: [
          for (final s in segnalazioni)
            [
              Text(testoSegnalazione(s.tipo)),
              Text(testoData(s.creataIl)),
              Text(
                s.gestitaIl == null ? 'Da gestire' : testoData(s.gestitaIl!),
              ),
              Text(s.nota ?? ''),
            ],
        ],
      ),
  ]);
}

class _Sezione extends StatelessWidget {
  const _Sezione(this.titolo, this.figli, {this.azioni = const []});

  final String titolo;
  final List<Widget> figli;

  /// I pulsanti accanto al titolo.
  final List<Widget> azioni;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(
                titolo,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            ...azioni,
          ],
        ),
        const SizedBox(height: 4),
        const Divider(height: 1),
        const SizedBox(height: 8),
        ...figli,
      ],
    ),
  );
}

/// Un campo: l'etichetta a sinistra, il valore a destra.
class _Campo extends StatelessWidget {
  const _Campo(this.etichetta, this.valore);

  final String etichetta;
  final String? valore;

  @override
  Widget build(BuildContext context) {
    final testo = valore;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                etichetta,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Text(testo == null || testo.isEmpty ? _vuoto : testo),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un testo con, sotto, l'eventuale segno.
class _ConSegno extends StatelessWidget {
  const _ConSegno(this.testo, this.segno);

  final String testo;
  final String? segno;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(testo),
      if (segno case final segno?)
        Padding(padding: const EdgeInsets.only(top: 4), child: Segno(segno)),
    ],
  );
}

/// Un elenco a colonne di larghezza relativa, con i titoli.
class _Tabella extends StatelessWidget {
  const _Tabella({
    required this.titoli,
    required this.pesi,
    required this.righe,
  });

  final List<String> titoli;
  final List<int> pesi;
  final List<List<Widget>> righe;

  Widget _riga(List<Widget> celle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < celle.length; i++)
          Expanded(
            flex: pesi[i],
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: celle[i],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final stile = Theme.of(context).textTheme.labelLarge;
    return Column(
      children: [
        _riga([for (final titolo in titoli) Text(titolo, style: stile)]),
        const Divider(height: 1),
        for (final celle in righe) ...[_riga(celle), const Divider(height: 1)],
      ],
    );
  }
}
