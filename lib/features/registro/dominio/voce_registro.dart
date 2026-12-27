import 'dart:convert';

import '../../../core/api/data_api.dart';

/// Una voce di `GET /registro` (Specifiche 7.8, DFE-65, DFE-66).
///
/// I valori prima e dopo possono essere dati sanitari: restano in memoria
/// finché la pagina è aperta e non vanno in log, testi d'errore o `toString`.
final class VoceRegistro {
  const VoceRegistro({
    required this.id,
    required this.tabella,
    required this.idRiga,
    required this.operazione,
    required this.valoriPrima,
    required this.valoriDopo,
    required this.versione,
    required this.oraModifica,
    required this.dataOra,
    required this.autore,
    required this.nomeUtenteAutore,
    required this.pc,
  });

  /// Solleva `TypeError` o `FormatException` se la forma non è quella del
  /// contratto: `ClientApi` lo trasforma in `ErroreRispostaNonValida`.
  factory VoceRegistro.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final chi = dati['autore'] as Map<String, Object?>?;
    final modifica = dati['ora_modifica'] as String?;
    return VoceRegistro(
      id: dati['id']! as int,
      tabella: dati['tabella'] as String?,
      idRiga: dati['id_riga'] as String?,
      operazione: dati['operazione']! as String,
      valoriPrima: dati['valori_prima'] as Map<String, Object?>?,
      valoriDopo: dati['valori_dopo'] as Map<String, Object?>?,
      versione: dati['versione'] as int?,
      oraModifica: modifica == null ? null : leggiDataOra(modifica),
      dataOra: leggiDataOra(dati['data_ora']! as String),
      autore: chi == null
          ? null
          : '${chi['cognome']! as String} ${chi['nome']! as String}',
      nomeUtenteAutore: chi == null ? null : chi['nome_utente']! as String,
      pc: dati['nome_dispositivo'] as String?,
    );
  }

  /// Una pagina di `GET /registro`, dalla voce più recente.
  static List<VoceRegistro> elencoDaJson(Object? json) => [
    for (final voce in json! as List<Object?>) VoceRegistro.daJson(voce),
  ];

  /// Il numero progressivo: le voci precedenti si chiedono con questo.
  final int id;

  /// Vuoti per accessi ed esportazioni.
  final String? tabella;
  final String? idRiga;

  /// Testo libero: il README del backend non elenca i valori (R-3).
  final String operazione;

  final Map<String, Object?>? valoriPrima;
  final Map<String, Object?>? valoriDopo;
  final int? versione;

  /// L'ora della modifica sulla postazione.
  final DateTime? oraModifica;

  /// L'ora del Server.
  final DateTime dataOra;

  /// «Cognome Nome»; `null` per i comandi sul Server e per gli accessi con un
  /// nome utente inesistente.
  final String? autore;
  final String? nomeUtenteAutore;

  /// Il nome del PC.
  final String? pc;

  /// La riga toccata, se la voce la dice per intero.
  ({String tabella, String id})? get riga {
    final t = tabella;
    final r = idRiga;
    return t == null || r == null ? null : (tabella: t, id: r);
  }
}

/// L'operazione che ha una spiegazione nel dettaglio (DFE-66).
const operazioneConflitto = 'CONFLITTO';

/// Un campo di una voce, con i due valori come si leggono.
final class CampoVoce {
  const CampoVoce(this.nome, this.prima, this.dopo);

  final String nome;
  final String prima;
  final String dopo;
}

const testoCampoAssente = '(non presente)';
const testoCampoVuoto = '(vuoto)';
const testoCampoSenzaCaratteri = '(testo vuoto)';

/// I valori così come arrivano (compresi «riservato» e «anonimizzato»): un
/// campo che non c'è si distingue da uno vuoto, e un valore di un tipo
/// inatteso si scrive come JSON senza essere un errore.
String _testo(Map<String, Object?>? valori, String campo) {
  if (valori == null || !valori.containsKey(campo)) return testoCampoAssente;
  return switch (valori[campo]) {
    null => testoCampoVuoto,
    '' => testoCampoSenzaCaratteri,
    final String testo => testo,
    final altro => jsonEncode(altro),
  };
}

/// I campi della voce, nell'ordine in cui arrivano (prima quelli di «prima»).
List<CampoVoce> campiVoce(VoceRegistro voce) => [
  for (final campo in <String>{
    ...?voce.valoriPrima?.keys,
    ...?voce.valoriDopo?.keys,
  })
    CampoVoce(
      campo,
      _testo(voce.valoriPrima, campo),
      _testo(voce.valoriDopo, campo),
    ),
];

/// Chi si può scegliere nel filtro «Autore» (DFE-67).
final class AutoreRegistro {
  const AutoreRegistro({required this.id, required this.descrizione});

  /// Legge `GET /utenti`, di cui qui servono solo id e nome.
  static List<AutoreRegistro> elencoDaJson(Object? json) => [
    for (final voce in json! as List<Object?>)
      AutoreRegistro._daJson(voce! as Map<String, Object?>),
  ];

  factory AutoreRegistro._daJson(Map<String, Object?> dati) => AutoreRegistro(
    id: dati['id']! as String,
    descrizione:
        '${dati['cognome']! as String} ${dati['nome']! as String} '
        '(${dati['nome_utente']! as String})',
  );

  final String id;

  /// «Cognome Nome (nome utente)».
  final String descrizione;
}
