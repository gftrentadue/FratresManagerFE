import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/client_api.dart';
import '../api/errore_api.dart';
import '../api/provider_api.dart';
import 'stato_connessione.dart';

/// Ogni quanto si interroga `GET /stato` (DFE-16, DFE-33).
const intervalloControlloStato = Duration(seconds: 5);

/// Tempo massimo di una risposta di `/stato` (DFE-26).
const timeoutControlloStato = Duration(seconds: 3);

/// Quanti controlli falliti di fila servono per passare da collegato a non
/// collegato (DFE-33).
const fallimentiPerNonCollegato = 2;

/// Interroga `GET /stato` e tiene lo stato del collegamento (DFE-32 … DFE-33).
///
/// Non dipende dalla sessione: continua dopo l'uscita, perché il login ne ha
/// bisogno. Una sola richiesta alla volta: se la precedente non è finita, lo
/// scatto del timer si salta. Non ritenta da sé (DFE-26): ci pensa il timer.
class ServizioConnessione extends Notifier<StatoConnessione> {
  bool _inVolo = false;
  int _fallimentiDiFila = 0;
  int _generazione = 0;

  @override
  StatoConnessione build() {
    _generazione++;
    _inVolo = false;
    _fallimentiDiFila = 0;
    final timer = Timer.periodic(
      intervalloControlloStato,
      (_) => unawaited(_controlla(manuale: false)),
    );
    ref.onDispose(timer.cancel);
    // Il primo controllo parte subito, non dopo 5 secondi.
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(_controlla(manuale: false));
    });
    return const InVerifica();
  }

  /// «Riprova ora» (DFE-34): controlla subito. Se una richiesta è già in volo
  /// non fa niente: la risposta arriva comunque tra poco.
  Future<void> riprovaOra() => _controlla(manuale: true);

  Future<void> _controlla({required bool manuale}) async {
    if (_inVolo) return;
    _inVolo = true;
    final generazione = _generazione;
    final attuale = state;
    if (manuale && attuale is NonCollegato) {
      state = attuale.conVerificaInCorso(true);
    }
    try {
      final ClientApi client = ref.read(clientApiProvider);
      await client.chiedi<bool>(
        'GET',
        '/stato',
        timeout: timeoutControlloStato,
        converti: _leggiStato,
      );
      if (_scaduto(generazione)) return;
      _fallimentiDiFila = 0;
      state = const Collegato();
    } on Object catch (errore) {
      if (_scaduto(generazione)) return;
      _fallito(errore);
    } finally {
      if (generazione == _generazione) _inVolo = false;
    }
  }

  bool _scaduto(int generazione) => generazione != _generazione || !ref.mounted;

  void _fallito(Object errore) {
    final motivo = _spiega(errore);
    switch (state) {
      case Collegato():
        _fallimentiDiFila++;
        // Un errore isolato durante il lavoro non blocca nessuno (DFE-33).
        if (_fallimentiDiFila >= fallimentiPerNonCollegato) state = motivo;
      case InVerifica() || NonCollegato():
        state = motivo;
    }
  }

  /// Collegato solo con 200 e `{versione, database: "ok"}` (DFE-32).
  static bool _leggiStato(Object? json) {
    if (json case {'versione': String _, 'database': 'ok'}) return true;
    throw const FormatException('Corpo di /stato diverso da quello atteso.');
  }

  static NonCollegato _spiega(Object errore) {
    switch (errore) {
      case ErroreServer(codice: 'DATABASE_NON_RAGGIUNGIBILE'):
        return const NonCollegato(
          motivo: MotivoNonCollegato.databaseNonRaggiungibile,
          messaggio:
              'Il Server risponde, ma il suo database no. Riprovare tra '
              'poco; se dura, avvisare l\'amministratore di sistema.',
        );
      case ErroreRete(certificatoNonValido: true):
        return NonCollegato(
          motivo: MotivoNonCollegato.certificatoNonValido,
          messaggio: errore.messaggio,
        );
      case ErroreRete():
        return NonCollegato(
          motivo: MotivoNonCollegato.serverNonRaggiungibile,
          messaggio: errore.messaggio,
        );
      case ErroreServer(:final statoHttp):
        return _rispostaInattesa(statoHttp);
      case ErroreRispostaNonValida(:final statoHttp):
        return _rispostaInattesa(statoHttp);
      default:
        return _rispostaInattesa(null);
    }
  }

  static NonCollegato _rispostaInattesa(int? statoHttp) => NonCollegato(
    motivo: MotivoNonCollegato.rispostaInattesa,
    messaggio:
        'Il Server ha risposto in modo inatteso'
        '${statoHttp == null ? '' : ' (stato $statoHttp)'}. '
        'Avvisare l\'amministratore di sistema.',
  );
}

/// Lo stato del collegamento. Non si chiude con la sessione: va tenuto vivo
/// per tutta la vita dell'app e si ferma con il `ProviderScope`.
final connessioneProvider =
    NotifierProvider<ServizioConnessione, StatoConnessione>(
      ServizioConnessione.new,
    );
