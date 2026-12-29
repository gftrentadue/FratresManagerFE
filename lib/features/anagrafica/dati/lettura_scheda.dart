import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/errore_api.dart';
import '../../../core/api/provider_api.dart';
import '../dominio/scheda.dart';
import 'repository_donatori.dart';

/// Che cosa mostra la pagina di una scheda.
class StatoScheda {
  const StatoScheda({this.scheda, this.inLettura = false, this.errore});

  /// L'ultima scheda letta bene. Resta se una rilettura fallisce, ma non se il
  /// Server dice che quella scheda non c'è più.
  final Scheda? scheda;

  final bool inLettura;

  /// L'esito dell'ultima lettura, se è andata male.
  final ErroreApi? errore;
}

/// I codici con cui il Server dice che la scheda non c'è più sotto questo
/// identificativo.
const _schedaSparita = {'SCHEDA_UNITA', 'DONATORE_NON_TROVATO'};

/// L'identificativo della scheda che resta dopo un'unione, se [errore] è uno
/// `SCHEDA_UNITA` e i dettagli si leggono; altrimenti `null`.
String? idSchedaCheResta(ErroreApi? errore) =>
    _idNeiDettagli(errore, 'SCHEDA_UNITA');

/// L'identificativo della scheda che ha già il codice fiscale inviato, se
/// [errore] è un `CODICE_FISCALE_GIA_PRESENTE` con i dettagli. Senza (il
/// vincolo del database, due richieste insieme) resta solo il messaggio.
String? idSchedaStessoCodice(ErroreApi? errore) =>
    _idNeiDettagli(errore, 'CODICE_FISCALE_GIA_PRESENTE');

String? _idNeiDettagli(ErroreApi? errore, String codice) {
  if (errore is! ErroreServer || errore.codice != codice) return null;
  return switch (errore.dettagli) {
    [{'id': final String id}, ...] => id,
    _ => null,
  };
}

/// La scheda di un donatore: si legge all'apertura della pagina e con
/// «Aggiorna»; nessuna rilettura a tempo (BK-17).
///
/// `autoDispose`: i dati sanitari non sopravvivono alla pagina.
class LetturaScheda extends Notifier<StatoScheda> {
  LetturaScheda(this.id);

  final String id;

  int _numero = 0;

  @override
  StatoScheda build() {
    ref.watch(tokenSessioneProvider);
    // Una risposta chiesta prima non vale più.
    _numero++;
    // Non si può cambiare lo stato dentro `build`: la lettura parte dopo.
    Future.microtask(leggi);
    return const StatoScheda(inLettura: true);
  }

  Future<void> leggi() async {
    if (!ref.mounted) return;
    if (ref.read(tokenSessioneProvider) == null) return;
    final mio = ++_numero;
    state = StatoScheda(scheda: state.scheda, inLettura: true);
    try {
      final scheda = await ref.read(repositoryDonatoriProvider).scheda(id);
      if (!ref.mounted || mio != _numero) return;
      state = StatoScheda(scheda: scheda);
    } on ErroreApi catch (errore) {
      if (!ref.mounted || mio != _numero) return;
      final sparita =
          errore is ErroreServer && _schedaSparita.contains(errore.codice);
      state = StatoScheda(
        scheda: sparita ? null : state.scheda,
        errore: errore,
      );
    }
  }
}

final letturaSchedaProvider = NotifierProvider.autoDispose
    .family<LetturaScheda, StatoScheda, String>(LetturaScheda.new);
