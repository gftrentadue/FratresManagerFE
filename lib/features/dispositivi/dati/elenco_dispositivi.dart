import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../dominio/pc.dart';
import 'repository_dispositivi.dart';

/// Che cosa mostra la pagina Dispositivi (DFE-61).
class StatoDispositivi {
  const StatoDispositivi({this.pc, this.inLettura = false, this.errore});

  /// L'ultimo elenco letto bene; `null` finché non se ne è letto uno. Una
  /// lettura fallita non lo svuota.
  final List<Pc>? pc;

  final bool inLettura;

  /// L'esito dell'ultima lettura, se è andata male.
  final ErroreApi? errore;
}

/// L'elenco dei PC: si legge all'apertura della pagina, dopo ogni scrittura e
/// con «Aggiorna»; nessun aggiornamento a tempo (DFE-61).
///
/// `autoDispose`: l'elenco non sopravvive alla pagina, quindi nemmeno a una
/// sessione chiusa.
class ElencoDispositivi extends Notifier<StatoDispositivi> {
  int _numero = 0;

  @override
  StatoDispositivi build() {
    // Non si può cambiare lo stato dentro `build`: la prima lettura parte dopo.
    Future.microtask(leggi);
    return const StatoDispositivi(inLettura: true);
  }

  /// Rilegge l'elenco. Vale solo l'ultima lettura partita.
  Future<void> leggi() async {
    if (!ref.mounted) return;
    final mio = ++_numero;
    state = StatoDispositivi(pc: state.pc, inLettura: true);
    try {
      final pc = await ref.read(repositoryDispositiviProvider).elenca();
      if (!ref.mounted || mio != _numero) return;
      state = StatoDispositivi(pc: pc);
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      state = StatoDispositivi(pc: state.pc, errore: errore);
    }
  }
}

final elencoDispositiviProvider =
    NotifierProvider.autoDispose<ElencoDispositivi, StatoDispositivi>(
      ElencoDispositivi.new,
    );
