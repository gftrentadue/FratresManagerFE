import '../api/client_api.dart';

/// `PUT /accesso/scala-testo` (README del backend, branch `feature/fase_7`,
/// «Dimensione del testo»): valore assoluto, ripetibile, senza `X-Operazione`,
/// `ora_modifica` e `versione`; vince l'ultima scelta.
abstract interface class RepositoryScala {
  /// Salva [scala] sull'utenza del token. Senza [tokenEsplicito] usa quello
  /// della sessione: un 401 la chiude come per ogni richiesta (DFE-46).
  /// Con [tokenEsplicito] (l'invio prima dell'uscita) non chiude niente.
  ///
  /// Solleva solo `ErroreApi`. Un solo tentativo: ripetere è di chi chiama.
  Future<void> salva(int scala, {String? tokenEsplicito, Duration? timeout});
}

class RepositoryScalaApi implements RepositoryScala {
  RepositoryScalaApi(this._client);

  final ClientApi _client;

  @override
  Future<void> salva(int scala, {String? tokenEsplicito, Duration? timeout}) =>
      _client.chiedi(
        'PUT',
        '/accesso/scala-testo',
        corpo: {'scala_testo': scala},
        converti: (_) {},
        tokenEsplicito: tokenEsplicito,
        timeout: timeout,
      );
}
