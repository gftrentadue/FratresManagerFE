/// La scheda di un donatore (`GET /donatori/{id}`; Specifiche 5.2, 5.6, 5.7,
/// 6.3 … 6.5). I campi sono quelli di `/api/v1/docs`.
///
/// Stati, categorie, tipi e controlli restano il testo del Server: un valore
/// nuovo si mostra com'è, non fa fallire la scheda.
///
/// I `daJson` sollevano `TypeError` o `FormatException` se la forma non è
/// quella del contratto: `ClientApi` li trasforma in `ErroreRispostaNonValida`.
library;

import '../../../core/api/data_api.dart';

/// Un oggetto JSON della risposta.
typedef Riga = Map<String, Object?>;

Giorno? _giorno(Object? testo) =>
    testo == null ? null : Giorno.daApi(testo as String);

DateTime? _istante(Object? testo) =>
    testo == null ? null : leggiDataOra(testo as String);

List<T> _elenco<T>(Object? json, T Function(Riga dati) daJson) => [
  for (final voce in json! as List<Object?>) daJson(voce! as Riga),
];

/// Un periodo di non disponibilità della scheda (6.4).
final class PeriodoScheda {
  const PeriodoScheda({
    required this.id,
    required this.motivoId,
    required this.motivo,
    required this.categoria,
    required this.automatico,
    required this.dataInizio,
    required this.dataFine,
    required this.prenotazioneId,
    required this.note,
    required this.versione,
  });

  factory PeriodoScheda.daJson(Riga dati) => PeriodoScheda(
    id: dati['id']! as String,
    motivoId: dati['motivo_id']! as String,
    motivo: dati['motivo']! as String,
    categoria: dati['categoria']! as String,
    automatico: dati['automatico']! as bool,
    dataInizio: Giorno.daApi(dati['data_inizio']! as String),
    dataFine: Giorno.daApi(dati['data_fine']! as String),
    prenotazioneId: dati['prenotazione_id'] as String?,
    note: dati['note'] as String?,
    versione: dati['versione']! as int,
  );

  final String id;
  final String motivoId;

  /// La descrizione del motivo.
  final String motivo;

  /// `SANITARIO` o `PERSONALE`.
  final String categoria;

  final bool automatico;
  final Giorno dataInizio;

  /// L'ultimo giorno del periodo, compreso.
  final Giorno dataFine;

  final String? prenotazioneId;
  final String? note;
  final int versione;

  /// Il giorno di inizio e quello di fine sono compresi.
  bool inCorso(Giorno giorno) =>
      dataInizio.compareTo(giorno) <= 0 && giorno.compareTo(dataFine) <= 0;
}

/// Una donazione dello storico (6.16).
final class DonazioneScheda {
  const DonazioneScheda({
    required this.id,
    required this.data,
    required this.tipoDonazioneId,
    required this.tipoCodice,
    required this.tipoDescrizione,
    required this.centroId,
    required this.centro,
    required this.fonte,
    required this.conteggiata,
    required this.prenotazioneId,
    required this.note,
    required this.versione,
  });

  factory DonazioneScheda.daJson(Riga dati) => DonazioneScheda(
    id: dati['id']! as String,
    data: Giorno.daApi(dati['data']! as String),
    tipoDonazioneId: dati['tipo_donazione_id']! as String,
    tipoCodice: dati['tipo_codice']! as String,
    tipoDescrizione: dati['tipo_descrizione']! as String,
    centroId: dati['centro_id'] as String?,
    centro: dati['centro'] as String?,
    fonte: dati['fonte']! as String,
    conteggiata: dati['conteggiata']! as bool,
    prenotazioneId: dati['prenotazione_id'] as String?,
    note: dati['note'] as String?,
    versione: dati['versione']! as int,
  );

  final String id;
  final Giorno data;
  final String tipoDonazioneId;
  final String tipoCodice;
  final String tipoDescrizione;
  final String? centroId;

  /// Il nome della struttura; manca per molte donazioni storiche.
  final String? centro;

  /// `MIGRAZIONE`, `GIORNATA`, `OSPEDALE` o `MANUALE`.
  final String fonte;

  /// Falso se non conta per totali, limiti e benemerenze (5.6).
  final bool conteggiata;

  final String? prenotazioneId;
  final String? note;
  final int versione;
}

/// Un consenso registrato; per un mezzo e tipo assente vale «non raccolto»
/// (5.7).
final class ConsensoScheda {
  const ConsensoScheda({
    required this.id,
    required this.canale,
    required this.tipo,
    required this.stato,
    required this.raccoltoIl,
    required this.modo,
    required this.versione,
  });

  factory ConsensoScheda.daJson(Riga dati) => ConsensoScheda(
    id: dati['id']! as String,
    canale: dati['canale']! as String,
    tipo: dati['tipo']! as String,
    stato: dati['stato']! as String,
    raccoltoIl: _giorno(dati['raccolto_il']),
    modo: dati['modo'] as String?,
    versione: dati['versione']! as int,
  );

  final String id;
  final String canale;
  final String tipo;
  final String stato;
  final Giorno? raccoltoIl;
  final String? modo;
  final int versione;
}

/// Un avviso della scheda, gestito o no (6.19).
final class SegnalazioneScheda {
  const SegnalazioneScheda({
    required this.id,
    required this.tipo,
    required this.riferimento,
    required this.prenotazioneId,
    required this.creataIl,
    required this.gestitaIl,
    required this.nota,
    required this.versione,
  });

  factory SegnalazioneScheda.daJson(Riga dati) => SegnalazioneScheda(
    id: dati['id']! as String,
    tipo: dati['tipo']! as String,
    riferimento: dati['riferimento']! as String,
    prenotazioneId: dati['prenotazione_id'] as String?,
    creataIl: leggiDataOra(dati['creata_il']! as String),
    gestitaIl: _istante(dati['gestita_il']),
    nota: dati['nota'] as String?,
    versione: dati['versione']! as int,
  );

  final String id;
  final String tipo;

  /// Una data, un identificativo o entrambi, secondo il tipo: non si legge.
  final String riferimento;

  final String? prenotazioneId;
  final DateTime creataIl;
  final DateTime? gestitaIl;
  final String? nota;
  final int versione;
}

/// La scheda intera: anagrafica, dati sanitari, stato calcolato e storia.
///
/// Sono dati personali e sanitari: restano in memoria, mai in log, percorsi o
/// messaggi.
final class Scheda {
  const Scheda({
    required this.id,
    required this.matricola,
    required this.cognome,
    required this.nome,
    required this.sesso,
    required this.dataNascita,
    required this.luogoNascitaCodice,
    required this.luogoNascita,
    required this.luogoNascitaTesto,
    required this.codiceFiscale,
    required this.indirizzo,
    required this.civico,
    required this.cap,
    required this.comuneResidenza,
    required this.telefono,
    required this.telefono2,
    required this.telefonoDaVerificare,
    required this.email,
    required this.gruppoSanguigno,
    required this.fattoreRh,
    required this.stato,
    required this.motivoNonAttivo,
    required this.statoMostrato,
    required this.benemerito,
    required this.etaFertile,
    required this.etaFertileVerificataIl,
    required this.etaFertileDaVerificare,
    required this.segno65Anni,
    required this.dataNascitaMancante,
    required this.oggi,
    required this.primaDataUtile,
    required this.motivoNessunaData,
    required this.idoneoOggi,
    required this.fermaOggi,
    required this.giorniPreferiti,
    required this.preferenzeContatto,
    required this.consensoPrivacyIl,
    required this.daRivedere,
    required this.note,
    required this.anonimizzatoIl,
    required this.modificatoIl,
    required this.versione,
    required this.periodi,
    required this.donazioni,
    required this.consensi,
    required this.segnalazioni,
  });

  factory Scheda.daJson(Object? json) {
    final dati = json! as Riga;
    return Scheda(
      id: dati['id']! as String,
      matricola: dati['matricola']! as int,
      cognome: dati['cognome']! as String,
      nome: dati['nome']! as String,
      sesso: dati['sesso'] as String?,
      dataNascita: _giorno(dati['data_nascita']),
      luogoNascitaCodice: dati['luogo_nascita_codice'] as String?,
      luogoNascita: dati['luogo_nascita'] as String?,
      luogoNascitaTesto: dati['luogo_nascita_testo'] as String?,
      codiceFiscale: dati['codice_fiscale'] as String?,
      indirizzo: dati['indirizzo'] as String?,
      civico: dati['civico'] as String?,
      cap: dati['cap'] as String?,
      comuneResidenza: dati['comune_residenza'] as String?,
      telefono: dati['telefono'] as String?,
      telefono2: dati['telefono_2'] as String?,
      telefonoDaVerificare: dati['telefono_da_verificare']! as bool,
      email: dati['email'] as String?,
      gruppoSanguigno: dati['gruppo_sanguigno'] as String?,
      fattoreRh: dati['fattore_rh'] as String?,
      stato: dati['stato']! as String,
      motivoNonAttivo: dati['motivo_non_attivo'] as String?,
      statoMostrato: dati['stato_mostrato']! as String,
      benemerito: dati['benemerito']! as bool,
      etaFertile: dati['eta_fertile'] as bool?,
      etaFertileVerificataIl: _giorno(dati['eta_fertile_verificata_il']),
      etaFertileDaVerificare: dati['eta_fertile_da_verificare']! as bool,
      segno65Anni: dati['segno_65_anni']! as bool,
      dataNascitaMancante: dati['data_nascita_mancante']! as bool,
      oggi: Giorno.daApi(dati['oggi']! as String),
      primaDataUtile: _giorno(dati['prima_data_utile']),
      motivoNessunaData: dati['motivo_nessuna_data'] as String?,
      idoneoOggi: dati['idoneo_oggi'] as bool?,
      fermaOggi: [
        for (final controllo in dati['ferma_oggi']! as List<Object?>)
          controllo! as String,
      ],
      giorniPreferiti: dati['giorni_preferiti'] as int?,
      preferenzeContatto: dati['preferenze_contatto'] as String?,
      consensoPrivacyIl: _giorno(dati['consenso_privacy_il']),
      daRivedere: dati['da_rivedere'] as String?,
      note: dati['note'] as String?,
      anonimizzatoIl: _istante(dati['anonimizzato_il']),
      modificatoIl: leggiDataOra(dati['modificato_il']! as String),
      versione: dati['versione']! as int,
      periodi: _elenco(dati['periodi'], PeriodoScheda.daJson),
      donazioni: _elenco(dati['donazioni'], DonazioneScheda.daJson),
      consensi: _elenco(dati['consensi'], ConsensoScheda.daJson),
      segnalazioni: _elenco(dati['segnalazioni'], SegnalazioneScheda.daJson),
    );
  }

  final String id;
  final int matricola;
  final String cognome;
  final String nome;

  /// `M` o `F`.
  final String? sesso;

  final Giorno? dataNascita;
  final String? luogoNascitaCodice;

  /// Il nome del comune o dello Stato del codice.
  final String? luogoNascita;

  /// Il testo di Access, quando il codice manca.
  final String? luogoNascitaTesto;

  final String? codiceFiscale;
  final String? indirizzo;
  final String? civico;
  final String? cap;
  final String? comuneResidenza;
  final String? telefono;
  final String? telefono2;
  final bool telefonoDaVerificare;
  final String? email;
  final String? gruppoSanguigno;
  final String? fattoreRh;

  /// Quello salvato: `ATTIVO` o `NON_ATTIVO`.
  final String stato;

  final String? motivoNonAttivo;

  /// `ATTIVO`, `SOSPESO` o `NON_ATTIVO`.
  final String statoMostrato;

  final bool benemerito;
  final bool? etaFertile;
  final Giorno? etaFertileVerificataIl;
  final bool etaFertileDaVerificare;
  final bool segno65Anni;
  final bool dataNascitaMancante;

  /// La data italiana del Server con cui sono calcolati stato e idoneità.
  final Giorno oggi;

  /// Per il sangue intero: il primo giorno da [oggi], compreso, in cui nessun
  /// controllo ferma il donatore. Non è mai passata.
  final Giorno? primaDataUtile;

  final String? motivoNessunaData;

  /// `null` se il Server non può calcolarlo.
  final bool? idoneoOggi;

  /// I controlli che fermano il donatore oggi.
  final List<String> fermaOggi;

  /// Maschera dei giorni, da 1 a 127; `null` = tutti.
  final int? giorniPreferiti;

  final String? preferenzeContatto;
  final Giorno? consensoPrivacyIl;
  final String? daRivedere;
  final String? note;

  /// Se valorizzata, la scheda è in sola lettura.
  final DateTime? anonimizzatoIl;

  final DateTime modificatoIl;
  final int versione;
  final List<PeriodoScheda> periodi;
  final List<DonazioneScheda> donazioni;
  final List<ConsensoScheda> consensi;
  final List<SegnalazioneScheda> segnalazioni;

  String get cognomeNome => '$cognome $nome';

  bool get anonimizzata => anonimizzatoIl != null;
}
