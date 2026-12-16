import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../configurazione/configurazione.dart';
import '../configurazione/postazione.dart';
import 'client_api.dart';
import 'servizio_scrittura.dart';

/// Nessun ritento automatico dei provider (DFE-30): un errore dell'API si
/// mostra subito, non si ripete di nascosto fino a 10 volte. Va passato a
/// `ProviderScope` e a `ProviderContainer`.
Duration? nessunRitento(int tentativi, Object errore) => null;

/// La configurazione letta all'avvio. Va sostituita con `overrideWithValue`.
final configurazioneProvider = Provider<Configurazione>(
  (ref) => throw StateError('configurazioneProvider va sostituito all\'avvio'),
);

/// I dati della postazione letti all'avvio. Va sostituito con `overrideWithValue`.
final postazioneProvider = Provider<Postazione>(
  (ref) => throw StateError('postazioneProvider va sostituito all\'avvio'),
);

/// Il token della sessione, solo in memoria (DFE-7). `null` finché non si è
/// entrati e dopo l'uscita. Lo imposta l'accesso (P7); `ClientApi` lo toglie
/// quando il Server dice che non vale più (DFE-28).
class TokenSessione extends Notifier<String?> {
  @override
  String? build() => null;

  void imposta(String token) => state = token;

  void togli() => state = null;
}

final tokenSessioneProvider = NotifierProvider<TokenSessione, String?>(
  TokenSessione.new,
);

/// Solo per i test: sostituisce il collegamento di rete vero.
final adattatoreApiProvider = Provider<HttpClientAdapter?>((ref) => null);

final clientApiProvider = Provider<ClientApi>((ref) {
  final client = ClientApi(
    indirizzo: ref.watch(configurazioneProvider).indirizzoApi,
    idDispositivo: ref.watch(postazioneProvider).idDispositivo,
    // `read`: il token cambia a ogni accesso, il client resta lo stesso.
    token: () => ref.read(tokenSessioneProvider),
    sessioneNonValida: (_) => ref.read(tokenSessioneProvider.notifier).togli(),
    adattatore: ref.watch(adattatoreApiProvider),
  );
  ref.onDispose(client.chiudi);
  return client;
});

final servizioScritturaProvider = Provider<ServizioScrittura>(
  (ref) => ServizioScrittura(ref.watch(clientApiProvider)),
);
