import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/data_api.dart';
import '../../../core/api/provider_api.dart';
import '../dominio/filtri_registro.dart';
import '../dominio/voce_registro.dart';

/// Quante voci per volta (README del backend, «Registro»).
const vociPerPagina = 50;

/// Il registro delle modifiche, in sola lettura.
///
/// Solleva solo `ErroreApi`.
abstract interface class RepositoryRegistro {
  /// `GET /registro`: al massimo [vociPerPagina] voci dalla più recente; con
  /// [primaDi] quelle precedenti a quella voce.
  Future<List<VoceRegistro>> elenca(FiltriRegistro filtri, {int? primaDi});

  /// Gli utenti tra cui scegliere l'autore (`GET /utenti`).
  Future<List<AutoreRegistro>> autori();
}

class RepositoryRegistroApi implements RepositoryRegistro {
  RepositoryRegistroApi(this._client);

  final ClientApi _client;

  @override
  Future<List<VoceRegistro>> elenca(FiltriRegistro filtri, {int? primaDi}) {
    final dal = filtri.dal;
    final al = filtri.al;
    return _client.chiedi(
      'GET',
      '/registro',
      // I parametri vuoti li toglie `ClientApi`.
      parametri: {
        'limite': vociPerPagina,
        'prima_di': primaDi,
        'utente_id': filtri.idAutore,
        'tabella': filtri.tabella,
        'id_riga': filtri.idRiga,
        'operazione': filtri.operazione,
        // Dalla mezzanotte del giorno scelto…
        'dal': dal == null
            ? null
            : formattaDataOra(DateTime(dal.year, dal.month, dal.day)),
        // …a quella del giorno dopo «Al», esclusa. Si cambia il giorno e non
        // si sommano 24 ore: con l'ora legale un giorno ne ha 23 o 25.
        'al': al == null
            ? null
            : formattaDataOra(DateTime(al.year, al.month, al.day + 1)),
      },
      converti: VoceRegistro.elencoDaJson,
    );
  }

  @override
  Future<List<AutoreRegistro>> autori() =>
      _client.chiedi('GET', '/utenti', converti: AutoreRegistro.elencoDaJson);
}

final repositoryRegistroProvider = Provider<RepositoryRegistro>(
  (ref) => RepositoryRegistroApi(ref.watch(clientApiProvider)),
);
