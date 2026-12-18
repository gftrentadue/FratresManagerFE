import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../configurazione/configurazione.dart';
import '../configurazione/postazione.dart';
import 'client_api.dart';
import 'errore_api.dart';
import 'scritture_in_corso.dart';
import 'servizio_scrittura.dart';
import 'sessione.dart';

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

/// La sessione, solo in memoria (DFE-7, DFE-39): `null` finché non si è
/// entrati e dopo l'uscita. È la fonte unica per il router e per il token.
class SessioneUtente extends Notifier<Sessione?> {
  @override
  Sessione? build() => null;

  void apri(Sessione sessione) {
    ref.read(motivoFineSessioneProvider.notifier).togli();
    state = sessione;
  }

  /// Uscita voluta: nessun motivo da mostrare.
  void chiudi() => state = null;

  /// Il Server ha detto che la sessione non vale più (DFE-28). Si chiude solo
  /// se [token] è ancora quello attuale: la risposta tardiva di una richiesta
  /// partita con un token vecchio non tocca la sessione nuova (DFE-39).
  void chiudiPerErrore(ErroreServer errore, String token) {
    if (state?.token != token) return;
    ref.read(motivoFineSessioneProvider.notifier).imposta(errore.messaggio);
    state = null;
  }
}

final sessioneProvider = NotifierProvider<SessioneUtente, Sessione?>(
  SessioneUtente.new,
);

/// Il token della sessione, o `null` (DFE-7). Lo legge `ClientApi`.
final tokenSessioneProvider = Provider<String?>(
  (ref) => ref.watch(sessioneProvider)?.token,
);

/// Perché il Server ha chiuso la sessione mentre si lavorava: il login lo
/// mostra («La sessione è terminata: …») e lo toglie al tentativo seguente.
class MotivoFineSessione extends Notifier<String?> {
  @override
  String? build() => null;

  void imposta(String messaggio) => state = messaggio;

  void togli() => state = null;
}

final motivoFineSessioneProvider =
    NotifierProvider<MotivoFineSessione, String?>(MotivoFineSessione.new);

/// Solo per i test: sostituisce il collegamento di rete vero.
final adattatoreApiProvider = Provider<HttpClientAdapter?>((ref) => null);

final clientApiProvider = Provider<ClientApi>((ref) {
  final client = ClientApi(
    indirizzo: ref.watch(configurazioneProvider).indirizzoApi,
    idDispositivo: ref.watch(postazioneProvider).idDispositivo,
    // `read`: il token cambia a ogni accesso, il client resta lo stesso.
    token: () => ref.read(tokenSessioneProvider),
    sessioneNonValida: (errore, token) =>
        ref.read(sessioneProvider.notifier).chiudiPerErrore(errore, token),
    adattatore: ref.watch(adattatoreApiProvider),
  );
  ref.onDispose(client.chiudi);
  return client;
});

/// Le scritture in volo, per la conferma prima di chiudere o uscire (DFE-42).
final scrittureInCorsoProvider = Provider<ScrittureInCorso>(
  (ref) => ScrittureInCorso(),
);

final servizioScritturaProvider = Provider<ServizioScrittura>(
  (ref) => ServizioScrittura(
    ref.watch(clientApiProvider),
    inCorso: ref.watch(scrittureInCorsoProvider),
  ),
);
