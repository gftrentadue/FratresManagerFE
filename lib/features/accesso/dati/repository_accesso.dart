import '../../../core/api/client_api.dart';
import '../../../core/api/sessione.dart';

/// Login, primo accesso e uscita (README del backend, «Autenticazione»).
///
/// Solleva solo `ErroreApi`. Password e codice passano di qui e non si
/// scrivono mai in un testo di errore.
abstract interface class RepositoryAccesso {
  /// `POST /accesso`. Con un'utenza in attesa del primo accesso risponde
  /// 409 `PRIMO_ACCESSO_RICHIESTO`.
  Future<Sessione> accedi({
    required String nomeUtente,
    required String password,
    String? nomeDispositivo,
  });

  /// `POST /accesso/primo`: la risposta è quella del login.
  Future<Sessione> primoAccesso({
    required String nomeUtente,
    required String codice,
    required String password,
    required String confermaPassword,
    String? nomeDispositivo,
  });

  /// `POST /accesso/uscita` con il [token] dato (DFE-41): la sessione locale è
  /// già chiusa. Senza `mantieni_sessione` (DFE-7).
  Future<void> esci(String token, {Duration? timeout});
}

class RepositoryAccessoApi implements RepositoryAccesso {
  RepositoryAccessoApi(this._client);

  final ClientApi _client;

  @override
  Future<Sessione> accedi({
    required String nomeUtente,
    required String password,
    String? nomeDispositivo,
  }) => _client.chiedi(
    'POST',
    '/accesso',
    converti: Sessione.daJson,
    corpo: {
      'nome_utente': nomeUtente,
      'password': password,
      'nome_dispositivo': ?nomeDispositivo,
    },
  );

  @override
  Future<Sessione> primoAccesso({
    required String nomeUtente,
    required String codice,
    required String password,
    required String confermaPassword,
    String? nomeDispositivo,
  }) => _client.chiedi(
    'POST',
    '/accesso/primo',
    converti: Sessione.daJson,
    corpo: {
      'nome_utente': nomeUtente,
      'codice': codice,
      'password': password,
      'conferma_password': confermaPassword,
      'nome_dispositivo': ?nomeDispositivo,
    },
  );

  @override
  Future<void> esci(String token, {Duration? timeout}) => _client.chiedi(
    'POST',
    '/accesso/uscita',
    converti: (_) {},
    tokenEsplicito: token,
    timeout: timeout,
  );
}
