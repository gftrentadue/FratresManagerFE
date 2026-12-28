import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/provider_api.dart';
import '../dominio/elenchi.dart';

/// Gli elenchi di valori, in sola lettura, nell'ordine del Server. Per
/// LIVELLO_1, LIVELLO_2 e AMMINISTRATORE_SISTEMA.
///
/// Solleva solo `ErroreApi`.
abstract interface class RepositoryElenchi {
  /// `GET /comuni?cerca=…`: i nomi che iniziano con [testo]. Con meno di 2
  /// lettere il Server risponde `RICERCA_TROPPO_CORTA`.
  Future<List<Comune>> cercaComuni(String testo);

  /// `GET /motivi-non-disponibilita`.
  Future<List<MotivoNonDisponibilita>> motivi();

  /// `GET /tipi-donazione`, anche quelli non attivi.
  Future<List<TipoDonazione>> tipiDonazione();

  /// `GET /strutture`, anche quelle non attive.
  Future<List<Struttura>> strutture();
}

class RepositoryElenchiApi implements RepositoryElenchi {
  RepositoryElenchiApi(this._client);

  final ClientApi _client;

  @override
  Future<List<Comune>> cercaComuni(String testo) => _client.chiedi(
    'GET',
    '/comuni',
    parametri: {'cerca': testo},
    converti: Comune.elencoDaJson,
  );

  @override
  Future<List<MotivoNonDisponibilita>> motivi() => _client.chiedi(
    'GET',
    '/motivi-non-disponibilita',
    converti: MotivoNonDisponibilita.elencoDaJson,
  );

  @override
  Future<List<TipoDonazione>> tipiDonazione() => _client.chiedi(
    'GET',
    '/tipi-donazione',
    converti: TipoDonazione.elencoDaJson,
  );

  @override
  Future<List<Struttura>> strutture() =>
      _client.chiedi('GET', '/strutture', converti: Struttura.elencoDaJson);
}

final repositoryElenchiProvider = Provider<RepositoryElenchi>(
  (ref) => RepositoryElenchiApi(ref.watch(clientApiProvider)),
);
