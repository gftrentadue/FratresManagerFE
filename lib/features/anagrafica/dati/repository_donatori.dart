import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/provider_api.dart';
import '../dominio/ricerca.dart';

/// I donatori, per LIVELLO_1, LIVELLO_2 e AMMINISTRATORE_SISTEMA.
///
/// Solleva solo `ErroreApi`.
abstract interface class RepositoryDonatori {
  /// `GET /donatori?cerca=…`. Il testo è un dato personale: non si scrive da
  /// nessuna parte.
  Future<RisultatiRicerca> cerca(String testo);
}

class RepositoryDonatoriApi implements RepositoryDonatori {
  RepositoryDonatoriApi(this._client);

  final ClientApi _client;

  @override
  Future<RisultatiRicerca> cerca(String testo) => _client.chiedi(
    'GET',
    '/donatori',
    parametri: {'cerca': testo},
    converti: RisultatiRicerca.daJson,
  );
}

final repositoryDonatoriProvider = Provider<RepositoryDonatori>(
  (ref) => RepositoryDonatoriApi(ref.watch(clientApiProvider)),
);
