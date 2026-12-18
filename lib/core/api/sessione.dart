import '../configurazione/postazione.dart';

/// Il ruolo dell'utente collegato (Specifiche 7.7, campo `utente.ruolo`).
enum Ruolo {
  livello1('LIVELLO_1', 'Livello 1'),
  livello2('LIVELLO_2', 'Livello 2'),
  livello3('LIVELLO_3', 'Livello 3'),
  amministratoreSistema('AMMINISTRATORE_SISTEMA', 'Amministratore di sistema');

  const Ruolo(this.codice, this.etichetta);

  /// Il valore che scrive l'API.
  final String codice;

  /// Il nome da mostrare all'operatore.
  final String etichetta;

  /// `null` se il codice non è uno dei quattro ruoli.
  static Ruolo? daCodice(String codice) {
    for (final ruolo in values) {
      if (ruolo.codice == codice) return ruolo;
    }
    return null;
  }
}

/// Chi è collegato e con quale token (DFE-39). Esiste solo in memoria (DFE-7).
///
/// Non tiene `credenziale_offline` né `pc_di_sede`: sono del lavoro senza
/// rete (FE-5).
final class Sessione {
  const Sessione({
    required this.token,
    required this.id,
    required this.nome,
    required this.cognome,
    required this.nomeUtente,
    required this.ruolo,
    required this.scalaTesto,
  });

  /// Legge la risposta di `POST /accesso` e di `POST /accesso/primo`.
  ///
  /// Solleva `TypeError` o `FormatException` se la forma non è quella del
  /// contratto o se il ruolo è sconosciuto: `ClientApi` li trasforma in
  /// `ErroreRispostaNonValida` e il token non viene salvato. Una `scala_testo`
  /// che non è uno dei livelli vale 100, come in `postazione.json` (DFE-23).
  factory Sessione.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final utente = dati['utente']! as Map<String, Object?>;
    final ruolo = Ruolo.daCodice(utente['ruolo']! as String);
    if (ruolo == null) {
      throw const FormatException('Ruolo sconosciuto.');
    }
    final scala = utente['scala_testo'];
    return Sessione(
      token: dati['token']! as String,
      id: utente['id']! as String,
      nome: utente['nome']! as String,
      cognome: utente['cognome']! as String,
      nomeUtente: utente['nome_utente']! as String,
      ruolo: ruolo,
      scalaTesto: scala is int && livelliScalaTesto.contains(scala)
          ? scala
          : scalaTestoPredefinita,
    );
  }

  final String token;
  final String id;
  final String nome;
  final String cognome;
  final String nomeUtente;
  final Ruolo ruolo;
  final int scalaTesto;

  String get nomeCompleto => '$nome $cognome';

  /// Senza il token: una sessione finita per sbaglio in un log non lo mostra.
  @override
  String toString() => 'Sessione($nomeUtente, ${ruolo.codice})';
}
