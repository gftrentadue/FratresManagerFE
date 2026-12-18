import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/client_api.dart';
import '../../../core/api/operazione.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/api/servizio_scrittura.dart';
import '../../../core/api/sessione.dart';
import '../dominio/codice_primo_accesso.dart';
import '../dominio/utenza.dart';

/// Le utenze (README del backend, branch `feature/fase_7`, `/utenti`).
///
/// Solleva solo `ErroreApi`. Le scritture ricevono l'[Operazione] fissata
/// dalla schermata (DFE-25): chi la crea la riusa per il «Riprova» e per il
/// reinvio con `LAVORO_IN_SOSPESO`.
abstract interface class RepositoryUtenze {
  /// `GET /utenti`: nell'ordine del Server (cognome, nome).
  Future<List<Utenza>> elenca();

  /// `POST /utenti`: il nome utente lo calcola il Server (DFE-56).
  Future<RispostaScrittura> crea(
    Operazione operazione, {
    required String nome,
    required String cognome,
    required Ruolo ruolo,
  });

  /// `PATCH /utenti/{id}`: si inviano solo i campi dati (DFE-56).
  Future<RispostaScrittura> modifica(
    Operazione operazione, {
    required String id,
    required int versione,
    String? nome,
    String? cognome,
    Ruolo? ruolo,
  });

  /// `POST /utenti/{id}/disattivazione`.
  Future<RispostaScrittura> disattiva(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  });

  /// `POST /utenti/{id}/reimpostazione-password`.
  Future<RispostaScrittura> reimpostaPassword(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  });

  /// `POST /utenti/{id}/riattivazione`.
  Future<RispostaScrittura> riattiva(
    Operazione operazione, {
    required String id,
    required int versione,
  });

  /// `POST /utenti/{id}/codice-primo-accesso`: l'unica scrittura **senza**
  /// `X-Operazione`. Ogni risposta è un codice nuovo che annulla il
  /// precedente, quindi un solo tentativo e nessun ritento (DFE-59).
  Future<CodicePrimoAccesso> generaCodice(String id);
}

class RepositoryUtenzeApi implements RepositoryUtenze {
  RepositoryUtenzeApi(this._client, this._scrittura);

  final ClientApi _client;
  final ServizioScrittura _scrittura;

  @override
  Future<List<Utenza>> elenca() =>
      _client.chiedi('GET', '/utenti', converti: Utenza.elencoDaJson);

  @override
  Future<RispostaScrittura> crea(
    Operazione operazione, {
    required String nome,
    required String cognome,
    required Ruolo ruolo,
  }) => _scrittura.esegui(
    'POST',
    '/utenti',
    operazione: operazione,
    corpo: {'nome': nome, 'cognome': cognome, 'ruolo': ruolo.codice},
  );

  @override
  Future<RispostaScrittura> modifica(
    Operazione operazione, {
    required String id,
    required int versione,
    String? nome,
    String? cognome,
    Ruolo? ruolo,
  }) => _scrittura.esegui(
    'PATCH',
    '/utenti/$id',
    operazione: operazione,
    versione: versione,
    corpo: {'nome': ?nome, 'cognome': ?cognome, 'ruolo': ?ruolo?.codice},
  );

  @override
  Future<RispostaScrittura> disattiva(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  }) => _scrittura.esegui(
    'POST',
    '/utenti/$id/disattivazione',
    operazione: operazione,
    versione: versione,
    corpo: {'conferma_lavoro_in_sospeso': confermaLavoroInSospeso},
  );

  @override
  Future<RispostaScrittura> reimpostaPassword(
    Operazione operazione, {
    required String id,
    required int versione,
    bool confermaLavoroInSospeso = false,
  }) => _scrittura.esegui(
    'POST',
    '/utenti/$id/reimpostazione-password',
    operazione: operazione,
    versione: versione,
    corpo: {'conferma_lavoro_in_sospeso': confermaLavoroInSospeso},
  );

  @override
  Future<RispostaScrittura> riattiva(
    Operazione operazione, {
    required String id,
    required int versione,
  }) => _scrittura.esegui(
    'POST',
    '/utenti/$id/riattivazione',
    operazione: operazione,
    versione: versione,
  );

  @override
  Future<CodicePrimoAccesso> generaCodice(String id) => _client.chiedi(
    'POST',
    '/utenti/$id/codice-primo-accesso',
    converti: CodicePrimoAccesso.daJson,
  );
}

final repositoryUtenzeProvider = Provider<RepositoryUtenze>(
  (ref) => RepositoryUtenzeApi(
    ref.watch(clientApiProvider),
    ref.watch(servizioScritturaProvider),
  ),
);
