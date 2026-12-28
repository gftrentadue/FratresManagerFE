/// Date e ore come si leggono e si scrivono nell'interfaccia: `gg/mm/aaaa` e
/// 24 ore (DFE-15, DFE-84). Scritte a mano, senza inizializzare le date di
/// `intl`.
///
/// Gli istanti sono già nel fuso del PC (`leggiDataOra`); i giorni ([Giorno])
/// non hanno fuso.
library;

import '../api/data_api.dart';

String _due(int n) => n.toString().padLeft(2, '0');

String _data(int anno, int mese, int giorno) =>
    '${_due(giorno)}/${_due(mese)}/${anno.toString().padLeft(4, '0')}';

String testoData(DateTime istante) =>
    _data(istante.year, istante.month, istante.day);

String testoGiorno(Giorno giorno) =>
    _data(giorno.anno, giorno.mese, giorno.giorno);

String testoDataOra(DateTime istante) =>
    '${testoData(istante)} ${_due(istante.hour)}:${_due(istante.minute)}';

/// Con i secondi, per il registro (DFE-65).
String testoDataOraSecondi(DateTime istante) =>
    '${testoDataOra(istante)}:${_due(istante.second)}';

const messaggioDataScrittaMale = 'Scrivi la data come gg/mm/aaaa.';
const messaggioDataInesistente = 'Questa data non esiste.';

/// Legge una data scritta dall'operatore: giorno e mese di una o due cifre,
/// anno di quattro.
///
/// Restituisce `null` **solo** se il campo è vuoto. Un testo sbagliato solleva
/// `FormatException` con il messaggio da mostrare: non deve mai passare per
/// «nessuna data», che in una modifica cancellerebbe quella salvata.
Giorno? leggiGiornoScritto(String testo) {
  final pulito = testo.trim();
  if (pulito.isEmpty) return null;
  final parti = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(pulito);
  if (parti == null) throw const FormatException(messaggioDataScrittaMale);
  final giorno = Giorno.esistente(
    int.parse(parti[3]!),
    int.parse(parti[2]!),
    int.parse(parti[1]!),
  );
  if (giorno == null) throw const FormatException(messaggioDataInesistente);
  return giorno;
}
