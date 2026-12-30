/// Ciò che il modulo aperto (pagina o finestra) ha di non salvato (DFE-81,
/// DFE-94): lo legge chi sta per lasciarlo (menu, «Indietro», «Esci», la «X»).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Che cosa succede lasciando la pagina aperta.
sealed class StatoModulo {
  const StatoModulo();
}

/// Non si perde niente: si va.
final class ModuloPulito extends StatoModulo {
  const ModuloPulito();
}

/// Un invio è in volo: dalla pagina non si va finché non finisce.
final class ModuloInInvio extends StatoModulo {
  const ModuloInInvio();
}

/// Si perde qualcosa: prima si chiede conferma, con questi testi.
final class ModuloDaConfermare extends StatoModulo {
  const ModuloDaConfermare({required this.titolo, required this.testo});

  final String titolo;
  final String testo;
}

/// Le modifiche di una finestra non ancora salvate.
const abbandonoModifiche = ModuloDaConfermare(
  titolo: 'Abbandonare le modifiche?',
  testo: 'Le modifiche non sono salvate: i dati scritti andranno persi.',
);

/// Una modifica dall'esito incerto, per le righe che stanno in un elenco.
const abbandonoModificaIncerta = ModuloDaConfermare(
  titolo: 'Non so se la modifica è stata registrata',
  testo: 'Prima di ripeterla, controlla l\'elenco.',
);

/// La pagina o la finestra con un modulo si registra quando nasce e si toglie
/// quando sparisce. Una alla volta: è quella in primo piano.
class ModuloAperto {
  StatoModulo Function()? _stato;
  Future<void> Function()? _primaDiChiudere;

  /// Una domanda di uscita è già a schermo: non se ne apre una seconda.
  bool domandaAperta = false;

  StatoModulo get stato => _stato?.call() ?? const ModuloPulito();

  /// Con [primaDiChiudere] il modulo dice che cosa fare prima che l'app si
  /// chiuda: chiudendo l'app il suo `dispose` non fa in tempo (DFE-96).
  void registra(
    StatoModulo Function() stato, {
    Future<void> Function()? primaDiChiudere,
  }) {
    _stato = stato;
    _primaDiChiudere = primaDiChiudere;
  }

  /// Toglie [stato], se è ancora quello registrato.
  void togli(StatoModulo Function() stato) {
    if (_stato != stato) return;
    _stato = null;
    _primaDiChiudere = null;
  }

  /// Esegue ciò che il modulo aperto vuole fare prima della chiusura.
  Future<void> primaDiChiudere() => _primaDiChiudere?.call() ?? Future.value();
}

final moduloApertoProvider = Provider<ModuloAperto>((ref) => ModuloAperto());
