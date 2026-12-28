import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Che cosa risponde il server finto a una richiesta.
sealed class Esito {
  const Esito();
}

/// Il Server risponde con questo stato e questo corpo.
class Risponde extends Esito {
  const Risponde(this.stato, this.corpo);

  /// Risposta riuscita con un corpo JSON.
  Risponde.json(Object? dati, {int stato = 200})
    : this(stato, jsonEncode(dati));

  /// Risposta nella busta degli errori del contratto.
  Risponde.errore(
    int stato,
    String codice, {
    String messaggio = 'Messaggio di prova.',
    Object? dettagli,
  }) : this(
         stato,
         jsonEncode({
           'errore': {
             'codice': codice,
             'messaggio': messaggio,
             'dettagli': ?dettagli,
           },
         }),
       );

  final int stato;
  final String corpo;
}

/// La richiesta non arriva a destinazione, o la risposta non torna.
class Fallisce extends Esito {
  const Fallisce(this.crea);

  Fallisce.connessione()
    : this(
        (r) => DioException.connectionError(
          requestOptions: r,
          reason: 'rifiutata',
        ),
      );

  Fallisce.timeoutRicezione()
    : this(
        (r) => DioException.receiveTimeout(
          timeout: const Duration(seconds: 15),
          requestOptions: r,
        ),
      );

  /// Come esce dall'adattatore vero una connessione che cade a metà.
  Fallisce.socketCaduta()
    : this(
        (r) => DioException(
          requestOptions: r,
          error: const SocketException('connessione chiusa'),
        ),
      );

  Fallisce.certificato()
    : this((r) => DioException.badCertificate(requestOptions: r));

  final DioException Function(RequestOptions) crea;
}

/// La richiesta resta in sospeso finché il test non completa [futuro] con
/// l'esito vero (per provare le richieste che si sovrappongono).
class Attende extends Esito {
  const Attende(this.futuro);

  final Future<Esito> futuro;
}

class RichiestaRicevuta {
  RichiestaRicevuta({
    required this.metodo,
    required this.uri,
    required this.intestazioni,
    required this.corpo,
  });

  final String metodo;
  final Uri uri;
  final Map<String, String> intestazioni;

  /// Il corpo decodificato, o `null` se la richiesta non ne aveva.
  final Object? corpo;

  String? intestazione(String nome) => intestazioni[nome.toLowerCase()];
}

/// Server finto scritto a mano come adattatore di `dio` (DFE-11): registra le
/// richieste e risponde con gli esiti programmati, uno per richiesta.
class ServerFinto implements HttpClientAdapter {
  ServerFinto(List<Esito> esiti) : _esiti = [...esiti];

  final List<Esito> _esiti;
  final List<RichiestaRicevuta> richieste = [];

  /// Aggiunge un esito in fondo, per le prove che lo decidono a metà.
  void accoda(Esito esito) => _esiti.add(esito);

  /// Che cosa risponde a [richiesta]. Di norma il prossimo esito in coda.
  Esito prossimoEsito(RichiestaRicevuta richiesta) {
    if (_esiti.isEmpty) {
      throw StateError('Il server finto non ha più esiti programmati.');
    }
    return _esiti.removeAt(0);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final byte = <int>[];
    if (requestStream != null) {
      await for (final pezzo in requestStream) {
        byte.addAll(pezzo);
      }
    }
    richieste.add(
      RichiestaRicevuta(
        metodo: options.method,
        uri: options.uri,
        intestazioni: {
          for (final voce in options.headers.entries)
            voce.key.toLowerCase(): '${voce.value}',
        },
        corpo: byte.isEmpty ? null : jsonDecode(utf8.decode(byte)),
      ),
    );
    var esito = prossimoEsito(richieste.last);
    if (esito is Attende) esito = await esito.futuro;
    switch (esito) {
      case Attende():
        throw StateError('Un Attende non può contenere un altro Attende.');
      case Fallisce(:final crea):
        throw crea(options);
      case Risponde(:final stato, :final corpo):
        return ResponseBody.fromString(
          corpo,
          stato,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
    }
  }

  @override
  void close({bool force = false}) {}
}

/// Server finto con una coda di esiti per ogni indirizzo (`'POST /accesso'`),
/// per le prove dove le richieste di `/stato` (P6) e quelle dell'utente si
/// mescolano. `GET /stato` risponde sempre «collegato»; `GET /utenti`,
/// `GET /dispositivi` e `GET /registro` con un elenco vuoto, se non sono
/// programmati.
class ServerPerPercorso extends ServerFinto {
  ServerPerPercorso(Map<String, List<Esito>> esiti)
    : _perPercorso = {
        for (final v in esiti.entries) v.key: [...v.value],
      },
      super(const []);

  final Map<String, List<Esito>> _perPercorso;

  /// Aggiunge un esito in fondo alla coda di [chiave].
  void programma(String chiave, Esito esito) =>
      (_perPercorso[chiave] ??= []).add(esito);

  /// Le richieste fatte a [chiave], per esempio `'POST /accesso'`.
  List<RichiestaRicevuta> richiesteA(String chiave) => [
    for (final r in richieste)
      if (chiave == '${r.metodo} ${_percorso(r)}') r,
  ];

  static String _percorso(RichiestaRicevuta r) =>
      r.uri.path.replaceFirst(RegExp(r'^/api/v1'), '');

  @override
  Esito prossimoEsito(RichiestaRicevuta richiesta) {
    final chiave = '${richiesta.metodo} ${_percorso(richiesta)}';
    final coda = _perPercorso[chiave];
    if (coda != null && coda.isNotEmpty) return coda.removeAt(0);
    if (chiave == 'GET /stato') {
      return Risponde.json({'versione': '0.0.0', 'database': 'ok'});
    }
    // Le pagine con un elenco lo leggono da sole all'apertura.
    if (chiave == 'GET /utenti') return Risponde.json(<Object?>[]);
    if (chiave == 'GET /dispositivi') return Risponde.json(<Object?>[]);
    if (chiave == 'GET /registro') return Risponde.json(<Object?>[]);
    throw StateError('Nessun esito programmato per $chiave.');
  }
}
