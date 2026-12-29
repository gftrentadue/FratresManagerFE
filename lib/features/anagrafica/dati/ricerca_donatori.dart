import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../../../core/api/provider_api.dart';
import '../dominio/ricerca.dart';
import 'repository_donatori.dart';

/// Quanto si aspetta, dopo l'ultimo tasto, prima di cercare (DFE-79).
const pausaRicerca = Duration(milliseconds: 300);

/// Il massimo che il Server accetta in «cerca».
const lunghezzaMassimaRicerca = 100;

/// Che cosa mostra la pagina Donatori.
class StatoRicerca {
  const StatoRicerca({
    this.testo = '',
    this.risultati,
    this.testoRisultati,
    this.inLettura = false,
    this.errore,
    this.rifiutata = false,
  });

  /// Il testo del campo, com'è scritto.
  final String testo;

  /// Le ultime righe lette bene. Restano mentre si aspettano quelle nuove e se
  /// la lettura fallisce.
  final RisultatiRicerca? risultati;

  /// Il testo, senza spazi ai lati, a cui rispondono [risultati].
  final String? testoRisultati;

  final bool inLettura;

  /// L'esito dell'ultima lettura, se è andata male.
  final ErroreApi? errore;

  /// Il Server ha risposto `RICERCA_TROPPO_CORTA`.
  final bool rifiutata;

  /// Se suggerire di scrivere di più, che non è un errore: con un carattere
  /// solo, anche se è una cifra e quindi cerca già la matricola, e con un testo
  /// che non basta per cercare. Con il campo vuoto no.
  bool get mostraSuggerimento {
    final scritto = testo.trim();
    if (scritto.isEmpty) return false;
    return scritto.length == 1 || rifiutata || !bastaPerCercare(scritto);
  }

  /// Le righe mostrate rispondono a un testo che non è più quello del campo.
  bool get diAltroTesto => risultati != null && testoRisultati != testo.trim();

  StatoRicerca _con({String? testo, bool inLettura = false}) => StatoRicerca(
    testo: testo ?? this.testo,
    risultati: risultati,
    testoRisultati: testoRisultati,
    inLettura: inLettura,
  );
}

/// La ricerca dei donatori (DFE-79): si cerca dopo una pausa e vale solo la
/// risposta all'ultimo testo.
///
/// Testo e risultati sono dati personali: restano in memoria finché c'è il
/// guscio delle pagine protette (`ConservaRicerca`), cioè fino all'uscita, e
/// cambiando il token si ripartono da capo.
class RicercaDonatori extends Notifier<StatoRicerca> {
  int _numero = 0;
  Timer? _pausa;

  @override
  StatoRicerca build() {
    ref.watch(tokenSessioneProvider);
    // Una risposta chiesta prima non vale più.
    _numero++;
    ref.onDispose(() => _pausa?.cancel());
    return const StatoRicerca();
  }

  /// Il testo del campo è cambiato.
  void scrivi(String testo) {
    final cerca = testo.trim();
    if (cerca == state.testo.trim()) {
      state = StatoRicerca(
        testo: testo,
        risultati: state.risultati,
        testoRisultati: state.testoRisultati,
        inLettura: state.inLettura,
        errore: state.errore,
        rifiutata: state.rifiutata,
      );
      return;
    }
    _pausa?.cancel();
    // Subito, non alla partenza della richiesta: una risposta che arriva
    // durante la pausa è già vecchia.
    _numero++;
    if (!bastaPerCercare(cerca)) {
      state = StatoRicerca(testo: testo);
      return;
    }
    state = state._con(testo: testo);
    _pausa = Timer(pausaRicerca, leggi);
  }

  /// Cerca subito il testo del campo: alla fine della pausa, con Invio, con
  /// «Riprova» e tornando alla pagina.
  Future<void> leggi() async {
    if (!ref.mounted) return;
    _pausa?.cancel();
    final cerca = state.testo.trim();
    if (!bastaPerCercare(cerca)) return;
    // Uscita avvenuta durante la pausa: non si chiede più niente.
    if (ref.read(tokenSessioneProvider) == null) return;
    final mio = ++_numero;
    state = state._con(inLettura: true);
    try {
      final risultati = await ref.read(repositoryDonatoriProvider).cerca(cerca);
      if (!ref.mounted || mio != _numero) return;
      state = StatoRicerca(
        testo: state.testo,
        risultati: risultati,
        testoRisultati: cerca,
      );
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      state = errore is ErroreServer && errore.codice == 'RICERCA_TROPPO_CORTA'
          ? StatoRicerca(testo: state.testo, rifiutata: true)
          : StatoRicerca(
              testo: state.testo,
              risultati: state.risultati,
              testoRisultati: state.testoRisultati,
              errore: errore,
            );
    }
  }
}

final ricercaDonatoriProvider =
    NotifierProvider.autoDispose<RicercaDonatori, StatoRicerca>(
      RicercaDonatori.new,
    );
