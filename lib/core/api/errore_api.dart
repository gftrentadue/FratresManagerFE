/// Ciò che può andare storto in una richiesta all'API.
///
/// Tre famiglie, che l'interfaccia tratta in modo diverso: il Server ha
/// risposto con un errore ([ErroreServer]), il Server non si è raggiunto
/// ([ErroreRete]), la risposta non si capisce ([ErroreRispostaNonValida]).
sealed class ErroreApi implements Exception {
  const ErroreApi();

  /// Testo in italiano da mostrare all'operatore.
  String get messaggio;

  @override
  String toString() => messaggio;
}

/// Il Server ha risposto con la busta degli errori del contratto:
/// `{"errore": {"codice", "messaggio", "dettagli"}}`.
final class ErroreServer extends ErroreApi {
  const ErroreServer({
    required this.statoHttp,
    required this.codice,
    required this.messaggio,
    this.dettagli,
  });

  final int statoHttp;

  /// Codice stabile del contratto (`DATI_NON_VALIDI`, `LAVORO_IN_SOSPESO`…).
  final String codice;

  /// Testo del Server, pensato per l'operatore.
  @override
  final String messaggio;

  /// Un elenco di voci la cui forma dipende dal codice (README del backend,
  /// «Errori»): resta grezzo, lo legge la funzione che conosce il codice.
  final Object? dettagli;

  /// La sessione non vale più (DFE-28). Si decide dal codice, non dallo stato
  /// HTTP: `CREDENZIALI_NON_VALIDE` è un 401 del login e non chiude niente,
  /// mentre un PC revocato riceve un 403 su ogni richiesta.
  bool get chiudeLaSessione =>
      codice == 'NON_AUTENTICATO' || codice == 'DISPOSITIVO_REVOCATO';
}

/// Il Server non ha risposto: rete caduta, Server spento, tempo scaduto.
///
/// È l'unico errore che le scritture ritentano da sole (DFE-26): non si sa se
/// la richiesta sia arrivata.
final class ErroreRete extends ErroreApi {
  const ErroreRete({this.timeout = false, this.certificatoNonValido = false});

  /// Il Server c'era ma non ha risposto in tempo.
  final bool timeout;

  /// Il Server ha risposto, ma il suo certificato non è accettato (RNF-07).
  final bool certificatoNonValido;

  /// Ripetere la richiesta non serve se il certificato è rifiutato.
  bool get ritentabile => !certificatoNonValido;

  @override
  String get messaggio {
    if (certificatoNonValido) {
      return 'Il certificato del Server non è valido, quindi non mi collego. '
          'Avvisare l\'amministratore di sistema.';
    }
    return timeout
        ? 'Il Server non ha risposto in tempo. Riprovare tra poco.'
        : 'Non riesco a raggiungere il Server. Controllare il collegamento '
              'di rete e riprovare.';
  }
}

/// Il Server ha risposto, ma non nella forma del contratto: per esempio una
/// pagina d'errore di un intermediario, o un campo mancante.
final class ErroreRispostaNonValida extends ErroreApi {
  const ErroreRispostaNonValida({this.statoHttp});

  final int? statoHttp;

  @override
  String get messaggio =>
      'Il Server ha dato una risposta che non riesco a leggere'
      '${statoHttp == null ? '' : ' (stato $statoHttp)'}. '
      'Se si ripete, avvisare l\'amministratore di sistema.';
}
