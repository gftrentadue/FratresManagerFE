import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../dominio/utenza.dart';
import 'repository_utenze.dart';

/// Che cosa mostra la pagina Utenze (DFE-57).
class StatoElenco {
  const StatoElenco({this.utenze, this.inLettura = false, this.errore});

  /// L'ultimo elenco letto bene; `null` finché non se ne è letto uno. Una
  /// lettura fallita non lo svuota.
  final List<Utenza>? utenze;

  final bool inLettura;

  /// L'esito dell'ultima lettura, se è andata male.
  final ErroreApi? errore;
}

/// L'elenco delle utenze: si legge all'apertura della pagina, dopo ogni
/// scrittura riuscita e con «Aggiorna»; nessun aggiornamento a tempo (DFE-57).
///
/// `autoDispose`: l'elenco non sopravvive alla pagina, quindi nemmeno a una
/// sessione chiusa.
class ElencoUtenze extends Notifier<StatoElenco> {
  int _numero = 0;

  @override
  StatoElenco build() {
    // Non si può cambiare lo stato dentro `build`: la prima lettura parte dopo.
    Future.microtask(leggi);
    return const StatoElenco(inLettura: true);
  }

  /// Rilegge l'elenco. Vale solo l'ultima lettura partita: una risposta
  /// vecchia, arrivata dopo, non sostituisce quella nuova.
  Future<void> leggi() async {
    if (!ref.mounted) return;
    final mio = ++_numero;
    state = StatoElenco(utenze: state.utenze, inLettura: true);
    try {
      final utenze = await ref.read(repositoryUtenzeProvider).elenca();
      if (!ref.mounted || mio != _numero) return;
      state = StatoElenco(utenze: utenze);
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      state = StatoElenco(utenze: state.utenze, errore: errore);
    }
  }
}

final elencoUtenzeProvider =
    NotifierProvider.autoDispose<ElencoUtenze, StatoElenco>(ElencoUtenze.new);
