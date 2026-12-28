/// I quattro elenchi di valori dell'anagrafica (README del backend,
/// «Anagrafica e ricerca»; Specifiche 5.7). I campi sono quelli di
/// `/api/v1/docs`.
///
/// Categoria, tipo e unità di durata restano il testo del Server: un valore
/// nuovo si mostra com'è, non fa fallire l'elenco. Le voci non attive ci sono,
/// perché le donazioni storiche le citano: si mostrano, non si propongono.
///
/// I `daJson` sollevano `TypeError` se la forma non è quella del contratto:
/// `ClientApi` lo trasforma in `ErroreRispostaNonValida`.
library;

List<T> _elenco<T>(Object? json, T Function(Object? json) daJson) => [
  for (final voce in json! as List<Object?>) daJson(voce),
];

/// Un comune (o uno Stato) di `GET /comuni`.
final class Comune {
  const Comune({required this.codiceCatastale, required this.nome});

  factory Comune.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return Comune(
      codiceCatastale: dati['codice_catastale']! as String,
      nome: dati['nome']! as String,
    );
  }

  static List<Comune> elencoDaJson(Object? json) =>
      _elenco(json, Comune.daJson);

  /// Ciò che si salva nella scheda (DFE-84).
  final String codiceCatastale;

  /// Non è unico: ci sono comuni omonimi.
  final String nome;
}

/// Un motivo di non disponibilità (Specifiche 6.4).
final class MotivoNonDisponibilita {
  const MotivoNonDisponibilita({
    required this.id,
    required this.descrizione,
    required this.categoria,
    required this.durataValore,
    required this.durataUnita,
    required this.automatico,
  });

  factory MotivoNonDisponibilita.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return MotivoNonDisponibilita(
      id: dati['id']! as String,
      descrizione: dati['descrizione']! as String,
      categoria: dati['categoria']! as String,
      durataValore: dati['durata_valore'] as int?,
      durataUnita: dati['durata_unita'] as String?,
      automatico: dati['automatico']! as bool,
    );
  }

  static List<MotivoNonDisponibilita> elencoDaJson(Object? json) =>
      _elenco(json, MotivoNonDisponibilita.daJson);

  final String id;
  final String descrizione;

  /// `SANITARIO` o `PERSONALE`.
  final String categoria;

  /// Senza durata (`null`) la data di fine va indicata.
  final int? durataValore;

  /// `GIORNI` o `MESI`.
  final String? durataUnita;

  /// Nasce da solo: non si propone a mano.
  final bool automatico;
}

/// Un tipo di donazione di `GET /tipi-donazione`.
final class TipoDonazione {
  const TipoDonazione({
    required this.id,
    required this.codice,
    required this.descrizione,
    required this.attivo,
    required this.conteggiata,
  });

  factory TipoDonazione.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return TipoDonazione(
      id: dati['id']! as String,
      codice: dati['codice']! as String,
      descrizione: dati['descrizione']! as String,
      attivo: dati['attivo']! as bool,
      conteggiata: dati['conteggiata']! as bool,
    );
  }

  static List<TipoDonazione> elencoDaJson(Object? json) =>
      _elenco(json, TipoDonazione.daJson);

  final String id;
  final String codice;
  final String descrizione;
  final bool attivo;

  /// Falso se le donazioni di questo tipo non contano.
  final bool conteggiata;
}

/// La sede, un ospedale o un'unità di raccolta di `GET /strutture`.
final class Struttura {
  const Struttura({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.attivo,
  });

  factory Struttura.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return Struttura(
      id: dati['id']! as String,
      nome: dati['nome']! as String,
      tipo: dati['tipo']! as String,
      attivo: dati['attivo']! as bool,
    );
  }

  static List<Struttura> elencoDaJson(Object? json) =>
      _elenco(json, Struttura.daJson);

  final String id;
  final String nome;

  /// `SEDE`, `OSPEDALE` o `UNITA_RACCOLTA`.
  final String tipo;
  final bool attivo;
}
