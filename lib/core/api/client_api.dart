import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import 'errore_api.dart';

/// Trasforma il JSON già decodificato nel tipo voluto. Se il JSON non ha la
/// forma attesa può sollevare `TypeError` o `FormatException`: `ClientApi` li
/// trasforma in [ErroreRispostaNonValida].
typedef Converti<T> = T Function(Object? json);

/// Nelle opzioni di una richiesta: il token con cui è partita, se è quello
/// della sessione (DFE-39). Manca per le richieste senza token e per quelle
/// con un token esplicito.
const _chiaveTokenSessione = 'tokenSessione';
const _chiaveTokenEsplicito = 'tokenEsplicito';

/// Livello sottile sopra `dio` (DFE-5): intestazioni, tempi, busta degli
/// errori. Non conosce nessun indirizzo dell'API né nessun modello.
///
/// Non ritenta: ritentare è compito di chi sa se la richiesta si può ripetere
/// (`ServizioScrittura`, DFE-26).
class ClientApi {
  ClientApi({
    required Uri indirizzo,
    required String idDispositivo,
    required String? Function() token,
    required this._sessioneNonValida,
    HttpClientAdapter? adattatore,
    Duration timeoutConnessione = const Duration(seconds: 5),
    Duration timeoutRisposta = const Duration(seconds: 15),
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: indirizzo.toString(),
           connectTimeout: timeoutConnessione,
           receiveTimeout: timeoutRisposta,
           sendTimeout: timeoutRisposta,
           // Gli stati non 2xx li legge `chiedi`, con la busta degli errori.
           validateStatus: (_) => true,
           responseType: ResponseType.plain,
           headers: {'Accept': 'application/json'},
         ),
       ) {
    if (adattatore != null) _dio.httpClientAdapter = adattatore;
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (richiesta, passa) {
          richiesta.headers['X-Dispositivo'] = idDispositivo;
          final esplicito = richiesta.extra[_chiaveTokenEsplicito] as String?;
          final valore = esplicito ?? token();
          if (valore != null) {
            richiesta.headers['Authorization'] = 'Bearer $valore';
          }
          // Solo il token della sessione può chiuderla (DFE-39, DFE-41).
          richiesta.extra[_chiaveTokenSessione] = esplicito == null
              ? valore
              : null;
          passa.next(richiesta);
        },
      ),
    );
  }

  final Dio _dio;

  /// Chiamata quando il Server dice che la sessione non vale più (DFE-28),
  /// con il token usato dalla richiesta: chi la riceve chiude la sessione solo
  /// se quel token è ancora quello attuale (DFE-39).
  final void Function(ErroreServer errore, String token) _sessioneNonValida;

  /// Fa una richiesta e restituisce la risposta convertita.
  ///
  /// [idOperazione] è `X-Operazione`: lo passa solo `ServizioScrittura`, così
  /// login, primo accesso, uscita e richiesta del codice non lo hanno mai.
  /// [parametri] si passano sempre qui e mai nell'indirizzo: dio scrive il «+»
  /// come `%2B`. [timeout] sostituisce quelli predefiniti per questa richiesta.
  /// [tokenEsplicito] manda quel token al posto di quello della sessione e non
  /// chiude mai la sessione: serve all'uscita, che parte dopo aver chiuso la
  /// sessione locale (DFE-41).
  ///
  /// Solleva solo [ErroreApi].
  Future<T> chiedi<T>(
    String metodo,
    String percorso, {
    required Converti<T> converti,
    Map<String, Object?>? parametri,
    Object? corpo,
    String? idOperazione,
    String? tokenEsplicito,
    Duration? timeout,
  }) async {
    final Response<String> risposta;
    try {
      risposta = await _dio.request<String>(
        percorso,
        data: corpo,
        queryParameters: parametri == null
            ? null
            : {
                for (final voce in parametri.entries)
                  if (voce.value != null) voce.key: voce.value,
              },
        options: Options(
          method: metodo,
          headers: {'X-Operazione': ?idOperazione},
          extra: {_chiaveTokenEsplicito: ?tokenEsplicito},
          connectTimeout: timeout,
          receiveTimeout: timeout,
          sendTimeout: timeout,
        ),
      );
    } on DioException catch (e) {
      throw _traduci(e);
    }

    final stato = risposta.statusCode ?? 0;
    final testo = risposta.data ?? '';

    if (stato >= 200 && stato < 300) {
      try {
        return converti(testo.isEmpty ? null : jsonDecode(testo));
      } on FormatException {
        throw ErroreRispostaNonValida(statoHttp: stato);
      } on TypeError {
        throw ErroreRispostaNonValida(statoHttp: stato);
      }
    }

    final errore = _leggiBusta(stato, testo);
    final tokenUsato =
        risposta.requestOptions.extra[_chiaveTokenSessione] as String?;
    if (errore is ErroreServer &&
        errore.chiudeLaSessione &&
        tokenUsato != null) {
      _sessioneNonValida(errore, tokenUsato);
    }
    throw errore;
  }

  void chiudi() => _dio.close(force: true);

  ErroreApi _leggiBusta(int stato, String testo) {
    try {
      final dati = jsonDecode(testo);
      if (dati case {
        'errore': {'codice': final String codice, 'messaggio': final String m},
      }) {
        return ErroreServer(
          statoHttp: stato,
          codice: codice,
          messaggio: m,
          dettagli: (dati['errore'] as Map<Object?, Object?>)['dettagli'],
        );
      }
    } on FormatException {
      // Corpo che non è JSON: vale come busta mancante.
    }
    return ErroreRispostaNonValida(statoHttp: stato);
  }

  Object _traduci(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ErroreRete(timeout: true);
      case DioExceptionType.connectionError:
        return const ErroreRete();
      case DioExceptionType.badCertificate:
        return const ErroreRete(certificatoNonValido: true);
      case DioExceptionType.unknown:
        // Con l'adattatore vero una connessione che cade mentre arriva la
        // risposta esce spesso così, non come `connectionError`.
        if (e.error is IOException) return const ErroreRete();
        return e;
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.transformTimeout:
        return e;
    }
  }
}
