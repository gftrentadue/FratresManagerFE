import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/connessione/servizio_connessione.dart';
import '../../../core/connessione/stato_connessione.dart';
import '../dati/servizio_accesso.dart';
import 'campo_password.dart';
import 'contenitore_accesso.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';

/// Il login (DFE-43). Al primo accesso il codice ricevuto si scrive nel campo
/// password: il Server risponde 409 e si apre la schermata della nuova
/// password (DFE-40).
class SchermataLogin extends ConsumerStatefulWidget {
  const SchermataLogin({super.key});

  @override
  ConsumerState<SchermataLogin> createState() => _StatoSchermataLogin();
}

class _StatoSchermataLogin extends ConsumerState<SchermataLogin> {
  final _chiave = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _password = TextEditingController();
  final _focusNome = FocusNode();
  final _focusPassword = FocusNode();
  final _mostra = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _password.clear();
    _nome.dispose();
    _password.dispose();
    _focusNome.dispose();
    _focusPassword.dispose();
    _mostra.dispose();
    super.dispose();
  }

  Future<void> _invia() async {
    // La password torna nascosta a ogni invio, anche se il modulo è
    // incompleto (DFE-43).
    _mostra.value = false;
    if (!(_chiave.currentState?.validate() ?? false)) return;
    await ref
        .read(servizioAccessoProvider.notifier)
        .accedi(nomeUtente: _nome.text.trim(), password: _password.text);
  }

  void _collegamentoCambiato(StatoConnessione? prima, StatoConnessione dopo) {
    // Il guscio rimette il focus dov'era; se non c'era niente (all'avvio) lo
    // chiede il primo campo (nota di P6).
    if (!(prima?.coperto ?? false) || dopo.coperto) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final attuale = FocusManager.instance.primaryFocus;
      if (mounted && (attuale == null || attuale is FocusScopeNode)) {
        _focusNome.requestFocus();
      }
    });
  }

  void _esitoArrivato(StatoAccesso? prima, StatoAccesso dopo) {
    if (!(prima?.inCorso ?? false) || dopo.inCorso) return;
    // La password non resta nel campo dopo nessun esito (DFE-43).
    _password.clear();
    _mostra.value = false;
    if (dopo.errore != null) _focusPassword.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(connessioneProvider, _collegamentoCambiato);
    ref.listen(servizioAccessoProvider, _esitoArrivato);
    final stato = ref.watch(servizioAccessoProvider);
    final motivo = ref.watch(motivoFineSessioneProvider);
    final errore = stato.errore;
    return ContenitoreAccesso(
      children: [
        Text(
          'Fratres Manager',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text('Accesso', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 24),
        if (motivo != null) ...[
          RiquadroMessaggio(
            testo: 'La sessione è terminata: $motivo',
            errore: false,
          ),
          const SizedBox(height: 16),
        ],
        if (errore != null) ...[
          RiquadroMessaggio(testo: errore.messaggio),
          const SizedBox(height: 16),
        ],
        Form(
          key: _chiave,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nome,
                focusNode: _focusNome,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(100)],
                onFieldSubmitted: (_) => _focusPassword.requestFocus(),
                validator: (valore) => (valore ?? '').trim().isEmpty
                    ? 'Scrivere il nome utente.'
                    : null,
                decoration: const InputDecoration(labelText: 'Nome utente'),
              ),
              const SizedBox(height: 16),
              CampoPassword(
                controller: _password,
                focusNode: _focusPassword,
                etichetta: 'Password',
                mostra: _mostra,
                aiuto: 'Al primo accesso scrivere qui il codice ricevuto.',
                alInvio: _invia,
                validatore: (valore) =>
                    (valore ?? '').isEmpty ? 'Scrivere la password.' : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: stato.inCorso ? null : _invia,
          child: Text(stato.inCorso ? 'Accesso in corso…' : 'Accedi'),
        ),
      ],
    );
  }
}
