import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/operazione.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/api/servizio_scrittura.dart';
import '../dominio/ricerca.dart';
import '../dominio/scheda.dart';

/// I donatori, per LIVELLO_1, LIVELLO_2 e AMMINISTRATORE_SISTEMA.
///
/// Solleva solo `ErroreApi`.
abstract interface class RepositoryDonatori {
  /// `GET /donatori?cerca=…`. Il testo è un dato personale: non si scrive da
  /// nessuna parte.
  Future<RisultatiRicerca> cerca(String testo);

  /// `GET /donatori/{id}`. Una scheda assorbita da un'unione risponde 404
  /// `SCHEDA_UNITA`, con la scheda che resta nei dettagli.
  Future<Scheda> scheda(String id);

  /// `POST /donatori`, con i soli campi compilati. La risposta ha anche la
  /// `matricola` assegnata.
  Future<RispostaScrittura> crea(
    Operazione operazione,
    Map<String, Object?> campi,
  );

  /// `PATCH /donatori/{id}`, con i soli campi cambiati e la [versione] letta;
  /// un `null` svuota il campo.
  Future<RispostaScrittura> modifica(
    Operazione operazione, {
    required String id,
    required int versione,
    required Map<String, Object?> campi,
  });
}

class RepositoryDonatoriApi implements RepositoryDonatori {
  RepositoryDonatoriApi(this._client, this._scrittura);

  final ClientApi _client;
  final ServizioScrittura _scrittura;

  @override
  Future<RispostaScrittura> crea(
    Operazione operazione,
    Map<String, Object?> campi,
  ) => _scrittura.esegui(
    'POST',
    '/donatori',
    operazione: operazione,
    corpo: campi,
  );

  @override
  Future<RispostaScrittura> modifica(
    Operazione operazione, {
    required String id,
    required int versione,
    required Map<String, Object?> campi,
  }) => _scrittura.esegui(
    'PATCH',
    '/donatori/${Uri.encodeComponent(id)}',
    operazione: operazione,
    corpo: campi,
    versione: versione,
  );

  @override
  Future<RisultatiRicerca> cerca(String testo) => _client.chiedi(
    'GET',
    '/donatori',
    parametri: {'cerca': testo},
    converti: RisultatiRicerca.daJson,
  );

  @override
  Future<Scheda> scheda(String id) => _client.chiedi(
    'GET',
    '/donatori/${Uri.encodeComponent(id)}',
    converti: Scheda.daJson,
  );
}

final repositoryDonatoriProvider = Provider<RepositoryDonatori>(
  (ref) => RepositoryDonatoriApi(
    ref.watch(clientApiProvider),
    ref.watch(servizioScritturaProvider),
  ),
);
