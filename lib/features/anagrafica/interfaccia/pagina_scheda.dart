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

/// Ciò che si scrive dove un campo non ha un valore.
const _vuoto = '—';

/// La scheda di un donatore in sola lettura (DFE-80): una pagina che scorre,
/// con l'intestazione e le sezioni.
class PaginaScheda extends ConsumerWidget {
  const PaginaScheda({super.key, required this.id, this.matricolaAssegnata});

  final String id;

  /// La matricola appena assegnata, arrivando da «Nuovo donatore» (DFE-81).
  final int? matricolaAssegnata;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stato = ref.watch(letturaSchedaProvider(id));
    final ruolo = ref.watch(sessioneProvider.select((s) => s?.ruolo));
    final tema = Theme.of(context);
    final scheda = stato.scheda;
    final errore = stato.errore;
    final resta = idSchedaCheResta(errore);
    void leggi() => ref.read(letturaSchedaProvider(id).notifier).leggi();
    // Il permesso lo decide il menu, in un posto solo.
    final vedeRegistro =
        ruolo != null && percorsoPermesso(ruolo, percorsoRegistro);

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
          if (matricolaAssegnata case final matricola?) ...[
            RiquadroMessaggio(
              testo: 'Matricola assegnata: $matricola',
              errore: false,
            ),
            const SizedBox(height: 8),
          ],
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
            _Intestazione(scheda),
            _Anagrafica(scheda),
            _Recapiti(scheda),
            _DatiSanitari(scheda),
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

class _Intestazione extends StatelessWidget {
  const _Intestazione(this.scheda);

  final Scheda scheda;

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
      ],
    );
  }
}

class _Anagrafica extends StatelessWidget {
  const _Anagrafica(this.scheda);

  final Scheda scheda;

  @override
  Widget build(BuildContext context) {
    final nascita = scheda.dataNascita;
    final sesso = scheda.sesso;
    return _Sezione('Anagrafica', [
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
    ]);
  }
}

class _Recapiti extends StatelessWidget {
  const _Recapiti(this.scheda);

  final Scheda scheda;

  @override
  Widget build(BuildContext context) {
    final via = [?scheda.indirizzo, ?scheda.civico].join(', ');
    final privacy = scheda.consensoPrivacyIl;
    return _Sezione('Recapiti', [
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
    ]);
  }
}

class _DatiSanitari extends StatelessWidget {
  const _DatiSanitari(this.scheda);

  final Scheda scheda;

  @override
  Widget build(BuildContext context) {
    final rh = scheda.fattoreRh;
    final verificata = scheda.etaFertileVerificataIl;
    return _Sezione('Dati sanitari e preferenze', [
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
      _Campo('Giorni preferiti', testoGiorniPreferiti(scheda.giorniPreferiti)),
      _Campo('Preferenze di contatto', scheda.preferenzeContatto),
      _Campo('Note', scheda.note),
    ]);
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
  const _Sezione(this.titolo, this.figli);

  final String titolo;
  final List<Widget> figli;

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
