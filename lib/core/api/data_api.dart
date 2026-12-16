/// Date e ore scambiate con l'API (DFE-29).
library;

/// Scrive [istante] ISO 8601 con l'offset del fuso del PC, `±HH:MM`.
///
/// `DateTime.toIso8601String()` non scrive l'offset per un `DateTime` locale,
/// e il Server vuole sempre il fuso. Anche UTC si scrive `+00:00`, non `Z`:
/// così c'è una sola forma. I secondi sono interi, senza frazioni.
String formattaDataOra(DateTime istante) =>
    formattaConOffset(istante, istante.toLocal().timeZoneOffset);

/// Come [formattaDataOra], con l'offset dato (per provare fusi diversi dal PC).
String formattaConOffset(DateTime istante, Duration offset) {
  // Con `isUtc` vero i campi sono quelli dell'ora a muro nel fuso scelto.
  final aMuro = istante.toUtc().add(offset);
  String due(int n) => n.toString().padLeft(2, '0');

  final minutiTotali = offset.inMinutes;
  final segno = minutiTotali < 0 ? '-' : '+';
  final assoluti = minutiTotali.abs();

  return '${aMuro.year.toString().padLeft(4, '0')}-${due(aMuro.month)}'
      '-${due(aMuro.day)}T${due(aMuro.hour)}:${due(aMuro.minute)}'
      ':${due(aMuro.second)}$segno${due(assoluti ~/ 60)}:${due(assoluti % 60)}';
}

/// Legge una data con fuso ricevuta dall'API e la porta nel fuso del PC.
///
/// Solleva `FormatException` se il testo non è una data.
DateTime leggiDataOra(String testo) => DateTime.parse(testo).toLocal();
