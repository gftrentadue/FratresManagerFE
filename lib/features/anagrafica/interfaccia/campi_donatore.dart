/// I campi comuni a «Nuovo donatore» e alle finestre della scheda.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Un campo di testo di una riga, con la lunghezza massima del contratto.
class CampoTesto extends StatelessWidget {
  const CampoTesto({
    super.key,
    required this.controller,
    required this.etichetta,
    this.abilitato = true,
    this.massimo,
    this.controlla,
    this.primo = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String etichetta;
  final bool abilitato;
  final int? massimo;
  final String? Function(String?)? controlla;

  /// Ha il cursore all'apertura.
  final bool primo;

  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: abilitato,
    autofocus: primo,
    textInputAction: TextInputAction.next,
    inputFormatters: [
      if (massimo != null) LengthLimitingTextInputFormatter(massimo),
    ],
    decoration: InputDecoration(labelText: etichetta, errorMaxLines: 3),
    validator: controlla,
    onChanged: onChanged,
  );
}

/// Un elenco a discesa. La voce [vuoto] vale «nessun valore»; con `null` non
/// c'è.
class CampoScelta<T extends Object> extends StatelessWidget {
  const CampoScelta({
    super.key,
    required this.etichetta,
    required this.valore,
    required this.voci,
    required this.onChanged,
    this.vuoto = 'Non indicato',
    this.aiuto,
    this.controlla,
    this.larghezza = double.infinity,
  });

  final String etichetta;
  final T? valore;
  final Map<T, String> voci;

  /// `null` se il campo è bloccato.
  final ValueChanged<T?>? onChanged;

  final String? vuoto;
  final String? aiuto;
  final String? Function(T?)? controlla;
  final double larghezza;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: ValueKey(etichetta),
    width: larghezza,
    child: DropdownButtonFormField<T?>(
      initialValue: valore,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: etichetta,
        helperText: aiuto,
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),
      items: [
        if (vuoto case final vuoto?) DropdownMenuItem<T?>(child: Text(vuoto)),
        for (final MapEntry(key: chiave, value: testo) in voci.entries)
          DropdownMenuItem<T?>(value: chiave, child: Text(testo)),
      ],
      validator: controlla,
      onChanged: onChanged,
    ),
  );
}
