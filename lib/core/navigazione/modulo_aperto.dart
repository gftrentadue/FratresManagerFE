/// Ciò che la pagina aperta ha di non salvato (DFE-81): lo legge chi sta per
/// lasciarla (menu, «Indietro», «Esci», la «X»).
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

/// La pagina con un modulo si registra quando nasce e si toglie quando
/// sparisce. Una alla volta: è quella in primo piano.
class ModuloAperto {
  StatoModulo Function()? _stato;

  /// La domanda è già a schermo: non se ne apre una seconda.
  bool domandaAperta = false;

  StatoModulo get stato => _stato?.call() ?? const ModuloPulito();

  void registra(StatoModulo Function() stato) => _stato = stato;

  /// Toglie [stato], se è ancora quello registrato.
  void togli(StatoModulo Function() stato) {
    if (_stato == stato) _stato = null;
  }
}

final moduloApertoProvider = Provider<ModuloAperto>((ref) => ModuloAperto());
