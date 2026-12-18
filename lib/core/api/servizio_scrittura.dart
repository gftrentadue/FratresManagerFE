import 'package:uuid/uuid.dart';

import 'client_api.dart';
import 'data_api.dart';
import 'errore_api.dart';
import 'operazione.dart';
import 'scritture_in_corso.dart';

/// Avviso di una scrittura riuscita: si mostra come informazione, non come
/// errore (README del backend, «Scritture»).
class AvvisoApi {
  const AvvisoApi({required this.codice, required this.messaggio});

  final String codice;
  final String messaggio;
}

/// Risposta di una scrittura: `{"id", "versione"}` e a volte `"avviso"`.
class RispostaScrittura {
  const RispostaScrittura({
    required this.id,
    required this.versione,
    this.avviso,
    this.dati = const {},
  });

  /// Solleva `TypeError` se la risposta non ha la forma del contratto:
  /// `ClientApi` lo trasforma in [ErroreRispostaNonValida].
  factory RispostaScrittura.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final avviso = dati['avviso'] as Map<String, Object?>?;
    return RispostaScrittura(
      id: dati['id']! as String,
      versione: dati['versione']! as int,
      avviso: avviso == null
          ? null
          : AvvisoApi(
              codice: avviso['codice']! as String,
              messaggio: avviso['messaggio']! as String,
            ),
      dati: dati,
    );
  }

  final String id;
  final int versione;
  final AvvisoApi? avviso;

  /// La risposta intera: alcune scritture hanno campi in più (la matricola).
  final Map<String, Object?> dati;

  /// Se la versione non è quella inviata più uno, qualcuno ha scritto nel
  /// frattempo: si rilegge prima di modificare ancora.
  bool richiedeRilettura(int versioneInviata) =>
      versione != versioneInviata + 1;
}

/// L'unico punto da cui passano le scritture (DFE-10, DFE-25, DFE-26).
///
/// Aggiunge `X-Operazione` e, nel corpo, `ora_modifica` e `versione`. Se la
/// rete cade ripete la richiesta con la **stessa** operazione: il Server la
/// applica una volta sola. Un errore del Server non si ripete da sé.
class ServizioScrittura {
  ServizioScrittura(
    this._client, {
    Orologio? orologio,
    Future<void> Function(Duration)? attendi,
    this.attese = const [Duration(seconds: 1), Duration(seconds: 3)],
    Uuid? uuid,
    ScrittureInCorso? inCorso,
  }) : _inCorso = inCorso ?? ScrittureInCorso(),
       _orologio = orologio ?? DateTime.now,
       _attendi = attendi ?? _pausa,
       _uuid = uuid ?? const Uuid();

  final ClientApi _client;
  final Orologio _orologio;
  final Future<void> Function(Duration) _attendi;
  final Uuid _uuid;
  final ScrittureInCorso _inCorso;

  /// Le pause tra un tentativo e il successivo: due pause, tre tentativi.
  final List<Duration> attese;

  /// Da chiamare quando l'operatore agisce, non a ogni tentativo.
  Operazione nuovaOperazione() =>
      Operazione(id: _uuid.v4(), oraModifica: _orologio());

  /// Esegue la scrittura. [corpo] ha i campi dell'operazione; [versione] è
  /// quella letta, per le modifiche.
  ///
  /// Solleva [ErroreApi]; dopo i tentativi falliti per la rete, l'ultimo
  /// [ErroreRete]. Il chiamante conserva [operazione] e la riusa se
  /// l'operatore ripete.
  Future<RispostaScrittura> esegui(
    String metodo,
    String percorso, {
    required Operazione operazione,
    Map<String, Object?> corpo = const {},
    int? versione,
  }) => _inCorso.segui(
    () => _esegui(
      metodo,
      percorso,
      operazione: operazione,
      corpo: corpo,
      versione: versione,
    ),
  );

  Future<RispostaScrittura> _esegui(
    String metodo,
    String percorso, {
    required Operazione operazione,
    required Map<String, Object?> corpo,
    int? versione,
  }) async {
    final completo = <String, Object?>{
      ...corpo,
      'ora_modifica': formattaDataOra(operazione.oraModifica),
      'versione': ?versione,
    };

    for (var tentativo = 0; ; tentativo++) {
      try {
        return await _client.chiedi(
          metodo,
          percorso,
          corpo: completo,
          idOperazione: operazione.id,
          converti: RispostaScrittura.daJson,
        );
      } on ErroreRete catch (errore) {
        if (!errore.ritentabile || tentativo >= attese.length) rethrow;
        await _attendi(attese[tentativo]);
      }
    }
  }
}

Future<void> _pausa(Duration durata) => Future<void>.delayed(durata);
