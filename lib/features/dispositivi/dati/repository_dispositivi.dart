import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/operazione.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/api/servizio_scrittura.dart';
import '../dominio/pc.dart';

/// I PC (README del backend, `/dispositivi`).
///
/// Solleva solo `ErroreApi`. Le scritture ricevono l'[Operazione] fissata
/// dalla schermata (DFE-25).
abstract interface class RepositoryDispositivi {
  /// `GET /dispositivi`: tutti, revocati compresi, nell'ordine del Server.
  Future<List<Pc>> elenca();

  /// `PATCH /dispositivi/{id}` con il solo nome.
  Future<RispostaScrittura> rinomina(
    Operazione operazione, {
    required String id,
    required int versione,
    required String nome,
  });

  /// `PATCH /dispositivi/{id}` con il solo segno «sede». La conferma del
  /// lavoro in sospeso si manda solo quando lo si toglie.
  Future<RispostaScrittura> impostaSede(
    Operazione operazione, {
    required String id,
    required int versione,
    required bool sede,
    bool confermaLavoroInSospeso = false,
  });

  /// `POST /dispositivi/{id}/revoca`.
  Future<RispostaScrittura> revoca(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  });

  /// `POST /dispositivi/{id}/riammissione`: non accetta la conferma del lavoro
  /// in sospeso.
  Future<RispostaScrittura> riammetti(
    Operazione operazione, {
    required String id,
    required int versione,
  });
}

class RepositoryDispositiviApi implements RepositoryDispositivi {
  RepositoryDispositiviApi(this._client, this._scrittura);

  final ClientApi _client;
  final ServizioScrittura _scrittura;

  @override
  Future<List<Pc>> elenca() =>
      _client.chiedi('GET', '/dispositivi', converti: Pc.elencoDaJson);

  @override
  Future<RispostaScrittura> rinomina(
    Operazione operazione, {
    required String id,
    required int versione,
    required String nome,
  }) => _scrittura.esegui(
    'PATCH',
    '/dispositivi/$id',
    operazione: operazione,
    versione: versione,
    corpo: {'nome': nome},
  );

  @override
  Future<RispostaScrittura> impostaSede(
    Operazione operazione, {
    required String id,
    required int versione,
    required bool sede,
    bool confermaLavoroInSospeso = false,
  }) => _scrittura.esegui(
    'PATCH',
    '/dispositivi/$id',
    operazione: operazione,
    versione: versione,
    corpo: {
      'sede': sede,
      if (!sede) 'conferma_lavoro_in_sospeso': confermaLavoroInSospeso,
    },
  );

  @override
  Future<RispostaScrittura> revoca(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  }) => _scrittura.esegui(
    'POST',
    '/dispositivi/$id/revoca',
    operazione: operazione,
    versione: versione,
    corpo: {'conferma_lavoro_in_sospeso': confermaLavoroInSospeso},
  );

  @override
  Future<RispostaScrittura> riammetti(
    Operazione operazione, {
    required String id,
    required int versione,
  }) => _scrittura.esegui(
    'POST',
    '/dispositivi/$id/riammissione',
    operazione: operazione,
    versione: versione,
  );
}

final repositoryDispositiviProvider = Provider<RepositoryDispositivi>(
  (ref) => RepositoryDispositiviApi(
    ref.watch(clientApiProvider),
    ref.watch(servizioScritturaProvider),
  ),
);
