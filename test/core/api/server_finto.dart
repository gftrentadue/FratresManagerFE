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
    if (_esiti.isEmpty) {
      throw StateError('Il server finto non ha più esiti programmati.');
    }
    var esito = _esiti.removeAt(0);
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
