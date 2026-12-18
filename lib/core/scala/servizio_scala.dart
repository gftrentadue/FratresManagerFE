import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/errore_api.dart';
import '../api/provider_api.dart';
import '../api/sessione.dart';
import '../connessione/servizio_connessione.dart';
import '../connessione/stato_connessione.dart';
import 'livelli_scala.dart';
import 'repository_scala.dart';

/// Quanto si aspetta, dopo l'ultima modifica, prima di salvare (DFE-46).
const attesaPrimaDelSalvataggio = Duration(seconds: 1);

/// Le pause tra un tentativo e il successivo: tre tentativi in tutto, come
/// per le scritture (DFE-26).
const pauseTraITentativi = [Duration(seconds: 1), Duration(seconds: 3)];

/// Il testo dell'avviso che la barra mostra se il salvataggio non riesce.
const avvisoScalaNonSalvata =
    'Scala del testo non salvata: al prossimo accesso tornerà il valore '
    'precedente.';

/// Che scala c'è e se il Server la ha.
class StatoScala {
  const StatoScala({required this.scala, this.nonSalvata = false});

  /// La scala in uso, in percentuale.
  final int scala;

  /// Il salvataggio sul Server è fallito e non è ancora riuscito (DFE-46).
  final bool nonSalvata;

  @override
  bool operator ==(Object other) =>
      other is StatoScala &&
      other.scala == scala &&
      other.nonSalvata == nonSalvata;

  @override
  int get hashCode => Object.hash(scala, nonSalvata);
}

/// Un salvataggio ancora da fare, da mandare prima dell'uscita (DFE-46).
///
/// [invioInCorso] è l'invio già partito, se c'è: chi manda il salvataggio
/// prima lo aspetta, così due invii non viaggiano insieme (DFE-46).
typedef SalvataggioInSospeso = ({
  String token,
  int scala,
  Future<void>? invioInCorso,
});

/// La scala del testo (DFE-45 … DFE-47).
///
/// Senza sessione vale 100 %: una modifica fatta prima del login non si salva
/// e non entra nella sessione. Con la sessione vale `utente.scala_testo`; una
/// modifica si applica subito e si salva dopo [attesaPrimaDelSalvataggio]
/// senza altre modifiche, un invio alla volta. Il PC non ricorda niente.
class ServizioScala extends Notifier<StatoScala> {
  Timer? _timer;

  /// Il token di chi ha cambiato la scala (quello della sessione).
  String? _token;

  /// L'ultimo valore che il Server ha di sicuro: il login o l'ultimo
  /// salvataggio riuscito.
  int _noto = scalaTestoPredefinita;

  bool _inVolo = false;

  /// Finisce quando l'invio in corso ha finito (con qualunque esito).
  Completer<void>? _invioInCorso;

  @override
  StatoScala build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen<Sessione?>(sessioneProvider, (prima, dopo) {
      _timer?.cancel();
      _timer = null;
      _token = dopo?.token;
      _noto = dopo?.scalaTesto ?? scalaTestoPredefinita;
      state = StatoScala(scala: _noto);
    });
    ref.listen<StatoConnessione>(connessioneProvider, (prima, dopo) {
      // Al ritorno del collegamento si ritenta una scelta non salvata.
      if (dopo is Collegato && state.nonSalvata && _token != null) {
        unawaited(_salva());
      }
    });
    final sessione = ref.read(sessioneProvider);
    _token = sessione?.token;
    _noto = sessione?.scalaTesto ?? scalaTestoPredefinita;
    return StatoScala(scala: _noto);
  }

  /// Applica [livello] subito; con la sessione lo salva tra poco.
  void imposta(int livello) {
    if (!livelliScalaTesto.contains(livello)) {
      throw ArgumentError.value(
        livello,
        'livello',
        'non è un livello previsto',
      );
    }
    if (livello == state.scala) return;
    final tornatoAlNoto = _token != null && livello == _noto;
    state = StatoScala(
      scala: livello,
      // Se è tornata al valore del Server non c'è più niente da salvare.
      nonSalvata: tornatoAlNoto ? false : state.nonSalvata,
    );
    if (_token == null) return;
    _timer?.cancel();
    _timer = tornatoAlNoto
        ? null
        : Timer(attesaPrimaDelSalvataggio, () => unawaited(_salva()));
  }

  /// Ctrl + (+1) e Ctrl − (−1): un livello alla volta, fermi agli estremi.
  void passo(int direzione) {
    final nuovo = livelloVicino(state.scala, direzione);
    if (nuovo != null) imposta(nuovo);
  }

  /// Ctrl 0.
  void ripristina() => imposta(scalaTestoPredefinita);

  /// Per l'uscita (DFE-46): se c'è un salvataggio ancora da fare lo consegna a
  /// chi chiude la sessione, che lo manda con il token esplicito prima
  /// dell'uscita. Va chiamato prima di chiudere la sessione.
  SalvataggioInSospeso? ritiraSalvataggio() {
    final token = _token;
    if (token == null || state.scala == _noto) return null;
    _timer?.cancel();
    _timer = null;
    return (
      token: token,
      scala: state.scala,
      invioInCorso: _invioInCorso?.future,
    );
  }

  Future<void> _salva() async {
    _timer?.cancel();
    _timer = null;
    final token = _token;
    if (token == null || _inVolo || state.scala == _noto) return;
    _inVolo = true;
    final finito = _invioInCorso = Completer<void>();
    final valore = state.scala;
    try {
      await _inviaConTentativi(valore, token);
      if (_token != token) return;
      _noto = valore;
      if (state.nonSalvata) state = StatoScala(scala: state.scala);
    } on ErroreApi {
      // La sessione, se il Server l'ha chiusa, l'ha già chiusa `ClientApi`.
      if (ref.mounted && _token == token) {
        state = StatoScala(scala: state.scala, nonSalvata: true);
      }
    } finally {
      _inVolo = false;
      _invioInCorso = null;
      finito.complete();
    }
    // Nel frattempo l'operatore può aver cambiato ancora.
    if (ref.mounted &&
        _token == token &&
        _timer == null &&
        state.scala != _noto &&
        !state.nonSalvata) {
      unawaited(_salva());
    }
  }

  /// Tre tentativi, con pause di 1 s e 3 s, solo su rete caduta o timeout
  /// (DFE-26). Si ferma se nel frattempo la sessione è un'altra.
  Future<void> _inviaConTentativi(int valore, String token) async {
    final repository = ref.read(repositoryScalaProvider);
    for (var tentativo = 0; ; tentativo++) {
      if (!ref.mounted || _token != token) return;
      try {
        await repository.salva(valore);
        return;
      } on ErroreRete catch (errore) {
        if (!errore.ritentabile || tentativo >= pauseTraITentativi.length) {
          rethrow;
        }
        await Future<void>.delayed(pauseTraITentativi[tentativo]);
      }
    }
  }
}

final repositoryScalaProvider = Provider<RepositoryScala>(
  (ref) => RepositoryScalaApi(ref.watch(clientApiProvider)),
);

final servizioScalaProvider = NotifierProvider<ServizioScala, StatoScala>(
  ServizioScala.new,
);

/// La scala in uso, in percentuale.
final scalaTestoProvider = Provider<int>(
  (ref) => ref.watch(servizioScalaProvider.select((stato) => stato.scala)),
);
