import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// La lunghezza massima che il backend accetta per una password o un codice.
const lunghezzaMassimaPassword = 200;

/// Campo password con il pulsante «mostra password» (DFE-43).
///
/// [mostra] è del chiamante, che lo rimette a `false` a ogni invio. Il
/// pulsante è raggiungibile con Tab. Niente correzione automatica né
/// suggerimenti.
class CampoPassword extends StatelessWidget {
  const CampoPassword({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.etichetta,
    required this.mostra,
    this.aiuto,
    this.errore,
    this.validatore,
    this.azione = TextInputAction.done,
    this.alInvio,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String etichetta;
  final ValueNotifier<bool> mostra;

  /// Testo sotto il campo.
  final String? aiuto;

  /// Errore dato dal Server per questo campo.
  final String? errore;
  final String? Function(String? valore)? validatore;
  final TextInputAction azione;

  /// Invio sul campo.
  final VoidCallback? alInvio;

  /// Il campo prende il fuoco appena la schermata si apre.
  final bool autofocus;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: mostra,
    builder: (context, visibile, _) => TextFormField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      obscureText: !visibile,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: azione,
      inputFormatters: [
        LengthLimitingTextInputFormatter(lunghezzaMassimaPassword),
      ],
      onFieldSubmitted: (_) => alInvio?.call(),
      validator: validatore,
      decoration: InputDecoration(
        labelText: etichetta,
        helperText: aiuto,
        helperMaxLines: 3,
        errorText: errore,
        errorMaxLines: 4,
        suffixIcon: IconButton(
          tooltip: visibile ? 'Nascondi password' : 'Mostra password',
          icon: Icon(visibile ? Icons.visibility_off : Icons.visibility),
          onPressed: () => mostra.value = !visibile,
        ),
      ),
    ),
  );
}
