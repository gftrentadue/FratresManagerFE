/// Date e ore scambiate con l'API (DFE-29).
///
/// Due cose diverse: un **istante** (`DateTime`, con il fuso) e un **giorno**
/// del calendario ([Giorno], senza orario né fuso: nascita, donazione,
/// periodo, consenso). Il tipo li tiene separati, così un giorno non passa
/// per una conversione di fuso che lo sposterebbe.
library;

/// Un giorno del calendario, nella forma `AAAA-MM-GG` del contratto.
final class Giorno implements Comparable<Giorno> {
  const Giorno._(this.anno, this.mese, this.giorno);

  /// I campi del calendario di [data], nel fuso in cui è già scritta: per il
  /// giorno scelto dal calendario e per «oggi».
  Giorno.daData(DateTime data) : this._(data.year, data.month, data.day);

  /// Legge una data ricevuta dall'API.
  ///
  /// Solleva `FormatException` se non è `AAAA-MM-GG` o se il giorno non
  /// esiste.
  factory Giorno.daApi(String testo) {
    final parti = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(testo);
    final letto = parti == null
        ? null
        : Giorno.esistente(
            int.parse(parti[1]!),
            int.parse(parti[2]!),
            int.parse(parti[3]!),
          );
    if (letto == null) throw const FormatException('Data non valida.');
    return letto;
  }

  /// Il giorno con questi campi, o `null` se non è nel calendario (per esempio
  /// il 30 febbraio, che `DateTime` sposterebbe a marzo).
  static Giorno? esistente(int anno, int mese, int giorno) {
    final data = DateTime.utc(anno, mese, giorno);
    final esiste =
        data.year == anno && data.month == mese && data.day == giorno;
    return esiste ? Giorno._(anno, mese, giorno) : null;
  }

  final int anno;
  final int mese;
  final int giorno;

  /// La forma da mandare all'API.
  String get perApi {
    String due(int n) => n.toString().padLeft(2, '0');
    return '${anno.toString().padLeft(4, '0')}-${due(mese)}-${due(giorno)}';
  }

  /// Solo per il calendario di Flutter, che lavora con `DateTime` locali.
  DateTime get aMezzanotte => DateTime(anno, mese, giorno);

  @override
  int compareTo(Giorno altro) {
    if (anno != altro.anno) return anno.compareTo(altro.anno);
    if (mese != altro.mese) return mese.compareTo(altro.mese);
    return giorno.compareTo(altro.giorno);
  }

  @override
  bool operator ==(Object other) =>
      other is Giorno &&
      other.anno == anno &&
      other.mese == mese &&
      other.giorno == giorno;

  @override
  int get hashCode => Object.hash(anno, mese, giorno);

  @override
  String toString() => perApi;
}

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
