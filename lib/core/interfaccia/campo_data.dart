import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/data_api.dart';
import 'finestra_protetta.dart';
import 'testo_date.dart';

const messaggioDataMancante = 'Scrivi la data.';

/// Il controllo di un campo data: il testo dell'errore, o `null` se va bene.
String? controllaData(String? testo, {bool obbligatoria = false}) {
  try {
    final giorno = leggiGiornoScritto(testo ?? '');
    return giorno == null && obbligatoria ? messaggioDataMancante : null;
  } on FormatException catch (errore) {
    return errore.message;
  }
}

/// Una data senza orario (DFE-84): si scrive a tastiera `gg/mm/aaaa`, o si
/// sceglie dal calendario con il pulsante.
///
/// Il valore si legge con `leggiGiornoScritto(controller.text)`, dopo aver
/// convalidato il `Form`; quando mostrare gli errori lo decide il `Form`
/// (DFE-73). [primo] e [ultimo] limitano solo il calendario: i limiti veri di
/// una data li controlla il Server.
class CampoData extends StatelessWidget {
  const CampoData({
    super.key,
    required this.controller,
    required this.etichetta,
    this.obbligatoria = false,
    this.abilitato = true,
    this.primo,
    this.ultimo,
    this.onChanged,
  });

  final TextEditingController controller;
  final String etichetta;
  final bool obbligatoria;
  final bool abilitato;
  final Giorno? primo;
  final Giorno? ultimo;

  /// Il testo cambiato, a tastiera o dal calendario.
  final ValueChanged<String>? onChanged;

  Future<void> _scegli(BuildContext context) async {
    final da = primo ?? Giorno.daData(DateTime(1900));
    final a = ultimo ?? Giorno.daData(DateTime(2100, 12, 31));

    // Il calendario parte dalla data scritta, o da oggi, dentro i suoi limiti.
    Giorno? scritto;
    try {
      scritto = leggiGiornoScritto(controller.text);
    } on FormatException {
      scritto = null;
    }
    var iniziale = scritto ?? Giorno.daData(DateTime.now());
    if (iniziale.compareTo(da) < 0) iniziale = da;
    if (iniziale.compareTo(a) > 0) iniziale = a;

    final scelto = await showDatePicker(
      context: context,
      initialDate: iniziale.aMezzanotte,
      firstDate: da.aMezzanotte,
      lastDate: a.aMezzanotte,
      // Anche il calendario si chiude se la sessione finisce.
      builder: (_, child) => FinestraProtetta(child: child!),
    );
    if (scelto == null || !context.mounted) return;
    final testo = testoGiorno(Giorno.daData(scelto));
    controller.text = testo;
    onChanged?.call(testo);
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: abilitato,
    keyboardType: TextInputType.datetime,
    textInputAction: TextInputAction.next,
    validator: (testo) => controllaData(testo, obbligatoria: obbligatoria),
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: etichetta,
      hintText: 'gg/mm/aaaa',
      errorMaxLines: 2,
      suffixIcon: IconButton(
        tooltip: 'Scegli dal calendario',
        icon: const Icon(Icons.event),
        onPressed: abilitato ? () => unawaited(_scegli(context)) : null,
      ),
    ),
  );
}
