/// Perché il client si considera non collegato (DFE-32, DFE-36).
enum MotivoNonCollegato {
  /// Rete assente, Server spento, tempo scaduto.
  serverNonRaggiungibile('Server non raggiungibile'),

  /// Il Server risponde ma il suo database no (503 `DATABASE_NON_RAGGIUNGIBILE`).
  databaseNonRaggiungibile('Server raggiungibile, database non raggiungibile'),

  /// Il Server ha risposto, ma non come da contratto: pagina d'errore di un
  /// intermediario, indirizzo sbagliato, corpo diverso da quello atteso.
  rispostaInattesa('Risposta inattesa dal Server'),

  /// Il Server c'è, ma il suo certificato non è accettato (RNF-07).
  certificatoNonValido('Certificato del Server non valido');

  const MotivoNonCollegato(this.titolo);

  final String titolo;
}

/// Stato del collegamento con il Server, deciso da `GET /stato` (DFE-16).
sealed class StatoConnessione {
  const StatoConnessione();

  /// Le schermate sono coperte e non si può lavorare (DFE-34).
  bool get coperto;
}

/// Prima risposta di `/stato` ancora da ricevere (DFE-33): la copertura c'è già.
final class InVerifica extends StatoConnessione {
  const InVerifica();

  @override
  bool get coperto => true;

  @override
  bool operator ==(Object other) => other is InVerifica;

  @override
  int get hashCode => (InVerifica).hashCode;
}

final class Collegato extends StatoConnessione {
  const Collegato();

  @override
  bool get coperto => false;

  @override
  bool operator ==(Object other) => other is Collegato;

  @override
  int get hashCode => (Collegato).hashCode;
}

final class NonCollegato extends StatoConnessione {
  const NonCollegato({
    required this.motivo,
    required this.messaggio,
    this.verificaInCorso = false,
  });

  final MotivoNonCollegato motivo;

  /// Testo in italiano che spiega all'operatore che cosa fare.
  final String messaggio;

  /// Un «Riprova ora» è in corso: la copertura non cambia, il pulsante si ferma.
  final bool verificaInCorso;

  @override
  bool get coperto => true;

  NonCollegato conVerificaInCorso(bool valore) => NonCollegato(
    motivo: motivo,
    messaggio: messaggio,
    verificaInCorso: valore,
  );

  @override
  bool operator ==(Object other) =>
      other is NonCollegato &&
      other.motivo == motivo &&
      other.messaggio == messaggio &&
      other.verificaInCorso == verificaInCorso;

  @override
  int get hashCode => Object.hash(motivo, messaggio, verificaInCorso);
}
