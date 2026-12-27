import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../dominio/filtri_registro.dart';
import '../dominio/voce_registro.dart';
import 'repository_registro.dart';

/// Che cosa mostra la pagina Registro (DFE-65).
class StatoRegistro {
  const StatoRegistro({
    required this.filtri,
    this.voci,
    this.altre = false,
    this.inLettura = false,
    this.inLetturaPrecedenti = false,
    this.errore,
    this.errorePrecedenti,
  });

  /// I filtri applicati, non quelli che si stanno scrivendo nella pagina.
  final FiltriRegistro filtri;

  /// Le voci lette con questi filtri; `null` finché la prima lettura non è
  /// andata bene.
  final List<VoceRegistro>? voci;

  /// L'ultima pagina era piena: forse ce ne sono altre.
  final bool altre;

  final bool inLettura;
  final bool inLetturaPrecedenti;

  /// L'esito dell'ultima lettura dall'alto, se è andata male.
  final ErroreApi? errore;

  /// L'esito dell'ultimo «Carica precedenti», se è andato male.
  final ErroreApi? errorePrecedenti;
}

/// Le voci del registro. Nasce con i filtri della pagina (quelli di
/// «Modifiche nel registro», o nessuno): così non parte una lettura senza
/// filtro quando se ne chiede uno.
///
/// `autoDispose`: i valori, che possono essere dati sanitari, non sopravvivono
/// alla pagina (DFE-66).
class ElencoRegistro extends Notifier<StatoRegistro> {
  ElencoRegistro(this.iniziali);

  final FiltriRegistro iniziali;

  /// Cambia a ogni lettura dall'alto: le risposte di una lettura superata,
  /// pagine precedenti comprese, si scartano.
  int _numero = 0;

  @override
  StatoRegistro build() {
    // Non si può cambiare lo stato dentro `build`: la prima lettura parte dopo.
    Future.microtask(aggiorna);
    return StatoRegistro(filtri: iniziali, inLettura: true);
  }

  /// Legge con [filtri]. Se sono nuovi le voci di prima spariscono subito: non
  /// devono restare sotto un filtro che non le riguarda.
  Future<void> applica(FiltriRegistro filtri) {
    if (filtri != state.filtri) state = StatoRegistro(filtri: filtri);
    return aggiorna();
  }

  /// Riparte dalle voci più recenti. Se fallisce restano quelle già lette.
  Future<void> aggiorna() async {
    if (!ref.mounted) return;
    final mio = ++_numero;
    final prima = state;
    state = StatoRegistro(
      filtri: prima.filtri,
      voci: prima.voci,
      altre: prima.altre,
      inLettura: true,
    );
    try {
      final voci = await ref
          .read(repositoryRegistroProvider)
          .elenca(prima.filtri);
      if (!ref.mounted || mio != _numero) return;
      state = StatoRegistro(
        filtri: prima.filtri,
        voci: voci,
        altre: voci.length >= vociPerPagina,
      );
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      state = StatoRegistro(
        filtri: prima.filtri,
        voci: prima.voci,
        altre: prima.altre,
        errore: errore,
      );
    }
  }

  /// Aggiunge le voci prima dell'ultima ricevuta. «Riprova» richiama questo:
  /// ripete la stessa pagina senza ripartire dall'alto.
  Future<void> precedenti() async {
    final prima = state;
    final voci = prima.voci;
    if (prima.inLettura ||
        prima.inLetturaPrecedenti ||
        !prima.altre ||
        voci == null ||
        voci.isEmpty) {
      return;
    }
    final mio = _numero;
    state = StatoRegistro(
      filtri: prima.filtri,
      voci: voci,
      altre: true,
      inLetturaPrecedenti: true,
    );
    try {
      final altre = await ref
          .read(repositoryRegistroProvider)
          .elenca(prima.filtri, primaDi: voci.last.id);
      if (!ref.mounted || mio != _numero) return;
      state = StatoRegistro(
        filtri: prima.filtri,
        voci: [...voci, ...altre],
        altre: altre.length >= vociPerPagina,
      );
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      state = StatoRegistro(
        filtri: prima.filtri,
        voci: voci,
        altre: true,
        errorePrecedenti: errore,
      );
    }
  }
}

final elencoRegistroProvider = NotifierProvider.autoDispose
    .family<ElencoRegistro, StatoRegistro, FiltriRegistro>(ElencoRegistro.new);

/// Gli utenti per il filtro «Autore». Se la lettura fallisce si spegne solo
/// quella tendina (DFE-67).
final autoriRegistroProvider = FutureProvider.autoDispose<List<AutoreRegistro>>(
  (ref) => ref.watch(repositoryRegistroProvider).autori(),
);
