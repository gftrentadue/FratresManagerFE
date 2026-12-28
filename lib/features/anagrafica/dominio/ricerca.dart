/// La ricerca del donatore (Specifiche 5.2; README del backend, «Anagrafica e
/// ricerca»). I campi sono quelli di `/api/v1/docs`.
///
/// Lo stato resta il testo del Server: un valore nuovo si mostra com'è, non fa
/// fallire la ricerca.
///
/// I `daJson` sollevano `TypeError` o `FormatException` se la forma non è
/// quella del contratto: `ClientApi` li trasforma in `ErroreRispostaNonValida`.
library;

import '../../../core/api/data_api.dart';

/// Se [testo] basta per cercare (DFE-79): una cifra, se ci sono solo cifre,
/// altrimenti 2 tra lettere e cifre. Apostrofi e punteggiatura non contano.
///
/// È solo per non fare richieste inutili: la regola vera è del Server, che
/// risponde `RICERCA_TROPPO_CORTA`.
bool bastaPerCercare(String testo) {
  final senzaSpazi = testo.replaceAll(RegExp(r'\s'), '');
  if (RegExp(r'^[0-9]+$').hasMatch(senzaSpazi)) return true;
  return RegExp(r'[\p{L}0-9]', unicode: true).allMatches(senzaSpazi).length >=
      2;
}

/// Lo stato mostrato di un donatore, come si scrive.
String testoStatoDonatore(String stato) => switch (stato) {
  'ATTIVO' => 'Attivo',
  'SOSPESO' => 'Sospeso',
  'NON_ATTIVO' => 'Non attivo',
  _ => stato,
};

/// Una riga dei risultati di `GET /donatori?cerca=…`.
final class DonatoreTrovato {
  const DonatoreTrovato({
    required this.id,
    required this.matricola,
    required this.cognome,
    required this.nome,
    required this.dataNascita,
    required this.telefono,
    required this.stato,
    required this.segno65Anni,
    required this.dataNascitaMancante,
    required this.matricolaUnita,
  });

  factory DonatoreTrovato.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final nascita = dati['data_nascita'] as String?;
    return DonatoreTrovato(
      id: dati['id']! as String,
      matricola: dati['matricola']! as int,
      cognome: dati['cognome']! as String,
      nome: dati['nome']! as String,
      dataNascita: nascita == null ? null : Giorno.daApi(nascita),
      telefono: dati['telefono'] as String?,
      stato: dati['stato']! as String,
      segno65Anni: dati['segno_65_anni']! as bool,
      dataNascitaMancante: dati['data_nascita_mancante']! as bool,
      matricolaUnita: dati['matricola_unita'] as int?,
    );
  }

  final String id;
  final int matricola;
  final String cognome;
  final String nome;
  final Giorno? dataNascita;
  final String? telefono;

  /// `ATTIVO`, `SOSPESO` o `NON_ATTIVO`.
  final String stato;

  final bool segno65Anni;
  final bool dataNascitaMancante;

  /// La matricola cercata, se è di una scheda unita in questa.
  final int? matricolaUnita;

  String get cognomeNome => '$cognome $nome';
}

/// La risposta di una ricerca: al massimo 50 righe.
final class RisultatiRicerca {
  const RisultatiRicerca({required this.risultati, required this.altri});

  factory RisultatiRicerca.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    return RisultatiRicerca(
      risultati: [
        for (final riga in dati['risultati']! as List<Object?>)
          DonatoreTrovato.daJson(riga),
      ],
      altri: dati['altri']! as bool,
    );
  }

  final List<DonatoreTrovato> risultati;

  /// Ce ne sono più di quelle restituite.
  final bool altri;
}
