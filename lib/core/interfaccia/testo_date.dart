/// Date e ore come si leggono nell'interfaccia: `gg/mm/aaaa` e 24 ore
/// (DFE-15). Scritte a mano, senza inizializzare le date di `intl`.
///
/// Gli istanti sono già nel fuso del PC (`leggiDataOra`).
library;

String _due(int n) => n.toString().padLeft(2, '0');

String testoData(DateTime istante) =>
    '${_due(istante.day)}/${_due(istante.month)}/'
    '${istante.year.toString().padLeft(4, '0')}';

String testoDataOra(DateTime istante) =>
    '${testoData(istante)} ${_due(istante.hour)}:${_due(istante.minute)}';

/// Con i secondi, per il registro (DFE-65).
String testoDataOraSecondi(DateTime istante) =>
    '${testoDataOra(istante)}:${_due(istante.second)}';
