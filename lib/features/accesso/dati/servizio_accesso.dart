import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../../../core/api/provider_api.dart';
import '../../../core/api/sessione.dart';
import '../../../core/scala/servizio_scala.dart';
import '../dominio/primo_accesso_in_corso.dart';
import 'repository_accesso.dart';

/// Quanto può durare l'uscita (DFE-41, DFE-42): oltre, si lascia perdere.
const limiteUscita = Duration(seconds: 3);

/// Il backend accetta al massimo 100 caratteri (Python conta i code point).
const lunghezzaMassimaNomeDispositivo = 100;

/// Il nome del computer da inviare come `nome_dispositivo`, troncato; `null`
/// se è vuoto (DFE-43).
String? nomeDispositivoPerServer(String nomeComputer) {
  final nome = nomeComputer.trim();
  if (nome.isEmpty) return null;
  final puntiDiCodice = nome.runes.toList();
  if (puntiDiCodice.length <= lunghezzaMassimaNomeDispositivo) return nome;
  return String.fromCharCodes(
    puntiDiCodice.take(lunghezzaMassimaNomeDispositivo),
  );
}

/// Esiti che, dalla schermata del primo accesso, riportano al login con il
/// messaggio (DFE-40). Un codice rigenerato nel frattempo, per esempio, esce
/// come `CREDENZIALI_NON_VALIDE`.
const codiciCheRiportanoAlLogin = {
  'CREDENZIALI_NON_VALIDE',
  'UTENZA_BLOCCATA',
  'DISPOSITIVO_REVOCATO',
  'UTENZA_DISATTIVATA',
};

/// Se l'errore è del Server e ha questo codice.
bool haCodice(ErroreApi? errore, String codice) =>
    errore is ErroreServer && errore.codice == codice;

/// Cosa sta succedendo nelle schermate di accesso.
class StatoAccesso {
  const StatoAccesso({this.inCorso = false, this.errore});

  /// Una richiesta di accesso è partita e non ha ancora risposta.
  final bool inCorso;

  /// L'esito dell'ultimo tentativo, se è andato male.
  final ErroreApi? errore;
}

final repositoryAccessoProvider = Provider<RepositoryAccesso>(
  (ref) => RepositoryAccessoApi(ref.watch(clientApiProvider)),
);

/// Il codice del primo accesso e il nome utente, finché serve (DFE-40). Si
/// toglie in ogni caso: successo, «Indietro», uscita, errore che riporta al
/// login. Non è `autoDispose`: tra il 409 e l'apertura della schermata non
/// c'è nessuno in ascolto.
class PrimoAccessoPendente extends Notifier<PrimoAccessoInCorso?> {
  @override
  PrimoAccessoInCorso? build() => null;

  void imposta(PrimoAccessoInCorso dati) => state = dati;

  void togli() => state = null;
}

final primoAccessoProvider =
    NotifierProvider<PrimoAccessoPendente, PrimoAccessoInCorso?>(
      PrimoAccessoPendente.new,
    );

/// Login, primo accesso e uscita (DFE-39 … DFE-41).
class ServizioAccesso extends Notifier<StatoAccesso> {
  Future<void>? _uscita;

  /// L'uscita in corso, se c'è: un secondo clic sulla «X» la aspetta, non ne
  /// fa partire un'altra (DFE-42).
  Future<void>? get uscitaInCorso => _uscita;

  @override
  StatoAccesso build() => const StatoAccesso();

  RepositoryAccesso get _repository => ref.read(repositoryAccessoProvider);

  String? get _nomeDispositivo =>
      nomeDispositivoPerServer(ref.read(postazioneProvider).nomeComputer);

  /// Il doppio invio si ferma qui, non solo nel pulsante disattivato: se
  /// un'altra richiesta è in corso, questa non parte (DFE-39).
  Future<void> accedi({
    required String nomeUtente,
    required String password,
  }) async {
    if (state.inCorso) return;
    state = const StatoAccesso(inCorso: true);
    ref.read(motivoFineSessioneProvider.notifier).togli();
    try {
      final sessione = await _repository.accedi(
        nomeUtente: nomeUtente,
        password: password,
        nomeDispositivo: _nomeDispositivo,
      );
      _entra(sessione);
    } on ErroreServer catch (errore) {
      if (errore.codice == 'PRIMO_ACCESSO_RICHIESTO') {
        // Il codice è quello scritto nel campo password (README, «Autenticazione»).
        ref
            .read(primoAccessoProvider.notifier)
            .imposta(
              PrimoAccessoInCorso(nomeUtente: nomeUtente, codice: password),
            );
        state = const StatoAccesso();
      } else {
        state = StatoAccesso(errore: errore);
      }
    } on ErroreApi catch (errore) {
      state = StatoAccesso(errore: errore);
    } catch (_) {
      state = const StatoAccesso();
      rethrow;
    }
  }

  /// Sceglie la prima password con il codice già controllato dal Server.
  Future<void> primoAccesso({
    required String password,
    required String confermaPassword,
  }) async {
    final dati = ref.read(primoAccessoProvider);
    if (dati == null || state.inCorso) return;
    state = const StatoAccesso(inCorso: true);
    try {
      final sessione = await _repository.primoAccesso(
        nomeUtente: dati.nomeUtente,
        codice: dati.codice,
        password: password,
        confermaPassword: confermaPassword,
        nomeDispositivo: _nomeDispositivo,
      );
      _entra(sessione);
    } on ErroreServer catch (errore) {
      if (codiciCheRiportanoAlLogin.contains(errore.codice)) {
        ref.read(primoAccessoProvider.notifier).togli();
      }
      state = StatoAccesso(errore: errore);
    } on ErroreApi catch (errore) {
      state = StatoAccesso(errore: errore);
    } catch (_) {
      state = const StatoAccesso();
      rethrow;
    }
  }

  /// «Indietro»: il codice si scarta e si torna al login.
  void annullaPrimoAccesso() {
    ref.read(primoAccessoProvider.notifier).togli();
    state = const StatoAccesso();
  }

  /// Uscita (DFE-41): la sessione locale si chiude subito, poi parte la
  /// richiesta con il token tenuto da parte, un solo tentativo, esito
  /// ignorato. Chi chiama di nuovo mentre è in corso riceve la stessa attesa,
  /// ma solo se nel frattempo non si è entrati di nuovo: la sessione nuova ha
  /// un token suo e va chiusa con una richiesta sua.
  Future<void> esci({
    Duration limite = limiteUscita,
    bool limiteTotale = false,
  }) {
    final inCorso = _uscita;
    if (inCorso != null && ref.read(sessioneProvider) == null) return inCorso;
    final nuova = _esci(limite, limiteTotale);
    _uscita = nuova;
    return nuova.whenComplete(() {
      if (identical(_uscita, nuova)) _uscita = null;
    });
  }

  Future<void> _esci(Duration limite, bool limiteTotale) async {
    final cronometro = Stopwatch()..start();
    final sessione = ref.read(sessioneProvider);
    if (sessione == null) return;
    // Prima di chiudere la sessione locale: poi la scala torna a 100 % e non si
    // saprebbe più che c'era una scelta da salvare (DFE-46).
    final scalaInSospeso = ref
        .read(servizioScalaProvider.notifier)
        .ritiraSalvataggio();
    final repositoryScala = ref.read(repositoryScalaProvider);
    ref.read(sessioneProvider.notifier).chiudi();
    ref.read(primoAccessoProvider.notifier).togli();
    ref.read(motivoFineSessioneProvider.notifier).togli();
    state = const StatoAccesso();
    try {
      if (scalaInSospeso != null) {
        // Il salvataggio (l'eventuale invio già partito e il nuovo) ha al
        // massimo [limite] in tutto; poi l'uscita parte comunque.
        final perSalvataggio = limiteTotale ? limite ~/ 2 : limite;
        final cronometroSalvataggio = Stopwatch()..start();
        try {
          await scalaInSospeso.invioInCorso?.timeout(perSalvataggio);
        } on Object {
          // Finito male o troppo lento: si manda comunque il valore finale.
        }
        final resto = perSalvataggio - cronometroSalvataggio.elapsed;
        if (resto > Duration.zero) {
          try {
            await repositoryScala
                .salva(
                  scalaInSospeso.scala,
                  tokenEsplicito: scalaInSospeso.token,
                  timeout: resto,
                )
                .timeout(resto);
          } on Object {
            // Non si può fare altro: la scelta resta solo su questo schermo.
          }
        }
      }
      // Alla chiusura della finestra [limite] è il tempo di tutto, salvataggio
      // della scala compreso (DFE-42, DFE-46).
      final perUscita = limiteTotale ? limite - cronometro.elapsed : limite;
      if (perUscita <= Duration.zero) return;
      await _repository
          .esci(sessione.token, timeout: perUscita)
          .timeout(perUscita);
    } on Object {
      // Il token non esiste più da nessuna parte: nessuno può usarlo (DFE-41).
    }
  }

  /// Chiusura della finestra (DFE-42): aspetta l'uscita già in corso; senza
  /// collegamento esce subito; altrimenti fa l'uscita (con l'eventuale
  /// salvataggio della scala, DFE-46) entro [limiteUscita] in tutto.
  Future<void> uscitaPerChiusura({required bool collegato}) async {
    final inCorso = _uscita;
    try {
      if (inCorso != null && ref.read(sessioneProvider) == null) {
        await inCorso.timeout(limiteUscita);
        return;
      }
      if (!collegato) return;
      // In tutto [limiteUscita]: al salvataggio della scala al massimo metà.
      await esci(limiteTotale: true).timeout(limiteUscita);
    } on TimeoutException {
      // Si chiude comunque la finestra.
    }
  }

  void _entra(Sessione sessione) {
    ref.read(primoAccessoProvider.notifier).togli();
    ref.read(sessioneProvider.notifier).apri(sessione);
    state = const StatoAccesso();
  }
}

final servizioAccessoProvider = NotifierProvider<ServizioAccesso, StatoAccesso>(
  ServizioAccesso.new,
);
