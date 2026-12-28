import 'package:material_ui/material_ui.dart';

import '../api/sessione.dart';

const percorsoDonatori = '/donatori';
const percorsoNuovoDonatore = '$percorsoDonatori/nuovo';
const percorsoUtenze = '/utenze';
const percorsoRegistro = '/registro';
const percorsoDispositivi = '/dispositivi';

/// La scheda di un donatore: nel percorso va solo l'identificativo, mai un
/// nome o un altro dato della persona (DFE-78).
String percorsoScheda(String id) =>
    '$percorsoDonatori/${Uri.encodeComponent(id)}';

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
    this.conSottopagine = false,
  });

  final String percorso;
  final String etichetta;
  final IconData icona;

  /// Se sotto la voce ci sono pagine `percorso/<qualcosa>` (DFE-78).
  final bool conSottopagine;

  /// Se [altro] è la pagina della voce o una sua sottopagina, di un solo
  /// livello: un percorso più lungo non ha una pagina e non è di nessuno.
  bool copre(String altro) {
    if (altro == percorso) return true;
    if (!conSottopagine || !altro.startsWith('$percorso/')) return false;
    final resto = altro.substring(percorso.length + 1);
    return resto.isNotEmpty && !resto.contains('/');
  }
}

const _donatori = VoceMenu(
  percorso: percorsoDonatori,
  etichetta: 'Donatori',
  icona: Icons.person_search,
  conSottopagine: true,
);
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

/// Le voci di menu del [ruolo], l'unico punto che le decide (DFE-19, DFE-50,
/// DFE-78).
///
/// Decide anche quali pagine il ruolo può aprire: un percorso che nessuna voce
/// copre riporta alla pagina iniziale. I permessi veri restano sull'API.
List<VoceMenu> vociMenu(Ruolo ruolo) => switch (ruolo) {
  Ruolo.livello1 => const [_donatori, _utenze, _registro],
  Ruolo.amministratoreSistema => const [
    _donatori,
    _utenze,
    _registro,
    _dispositivi,
  ],
  Ruolo.livello2 => const [_donatori],
  // Nessuna funzione in questa versione: L3 arriva con FE-3.
  Ruolo.livello3 => const [],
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
  return voci.any((voce) => voce.copre(percorso));
}
