import 'package:material_ui/material_ui.dart';

import '../api/sessione.dart';

const percorsoUtenze = '/utenze';
const percorsoRegistro = '/registro';
const percorsoDispositivi = '/dispositivi';

/// Il registro filtrato sulla storia di una riga (DFE-67).
String percorsoRegistroRiga({
  required String tabella,
  required String idRiga,
}) => Uri(
  path: percorsoRegistro,
  queryParameters: {'tabella': tabella, 'id_riga': idRiga},
).toString();

/// La pagina di chi non ha funzioni in questa versione (DFE-50).
const percorsoNessunaFunzione = '/';

/// Una voce del menu laterale.
class VoceMenu {
  const VoceMenu({
    required this.percorso,
    required this.etichetta,
    required this.icona,
  });

  final String percorso;
  final String etichetta;
  final IconData icona;
}

const _utenze = VoceMenu(
  percorso: percorsoUtenze,
  etichetta: 'Utenze',
  icona: Icons.people,
);
const _registro = VoceMenu(
  percorso: percorsoRegistro,
  etichetta: 'Registro',
  icona: Icons.history,
);
const _dispositivi = VoceMenu(
  percorso: percorsoDispositivi,
  etichetta: 'Dispositivi',
  icona: Icons.devices,
);

/// Le voci di menu del [ruolo], l'unico punto che le decide (DFE-19, DFE-50).
///
/// Decide anche quali pagine il ruolo può aprire: un percorso che non è qui
/// riporta alla pagina iniziale. I permessi veri restano sull'API.
List<VoceMenu> vociMenu(Ruolo ruolo) => switch (ruolo) {
  Ruolo.livello1 => const [_utenze, _registro],
  Ruolo.amministratoreSistema => const [_utenze, _registro, _dispositivi],
  // Nessuna funzione in questa versione: L2 arriva con FE-2, L3 con FE-3.
  Ruolo.livello2 || Ruolo.livello3 => const [],
};

/// Dove porta il login: la prima voce del ruolo, o la pagina «nessuna
/// funzione» se non ne ha.
String percorsoIniziale(Ruolo ruolo) {
  final voci = vociMenu(ruolo);
  return voci.isEmpty ? percorsoNessunaFunzione : voci.first.percorso;
}

/// Se il [ruolo] può stare su [percorso].
bool percorsoPermesso(Ruolo ruolo, String percorso) {
  final voci = vociMenu(ruolo);
  if (voci.isEmpty) return percorso == percorsoNessunaFunzione;
  return voci.any((voce) => voce.percorso == percorso);
}
