import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dati/servizio_accesso.dart';
import 'campo_password.dart';
import 'contenitore_accesso.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';

/// La scelta della prima password, dopo il 409 `PRIMO_ACCESSO_RICHIESTO`
/// (DFE-40). Il codice è già stato scritto nel login e sta in memoria.
class SchermataPrimoAccesso extends ConsumerStatefulWidget {
  const SchermataPrimoAccesso({super.key});

  @override
  ConsumerState<SchermataPrimoAccesso> createState() =>
      _StatoSchermataPrimoAccesso();
}

class _StatoSchermataPrimoAccesso extends ConsumerState<SchermataPrimoAccesso> {
  final _chiave = GlobalKey<FormState>();
  final _nuova = TextEditingController();
  final _conferma = TextEditingController();
  final _focusNuova = FocusNode();
  final _focusConferma = FocusNode();
  final _mostraNuova = ValueNotifier<bool>(false);
  final _mostraConferma = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _nuova.clear();
    _conferma.clear();
    _nuova.dispose();
    _conferma.dispose();
    _focusNuova.dispose();
    _focusConferma.dispose();
    _mostraNuova.dispose();
    _mostraConferma.dispose();
    super.dispose();
  }

  Future<void> _invia() async {
    // Le password tornano nascoste a ogni invio, anche se il modulo è
    // incompleto (DFE-43).
    _mostraNuova.value = false;
    _mostraConferma.value = false;
    if (!(_chiave.currentState?.validate() ?? false)) return;
    await ref
        .read(servizioAccessoProvider.notifier)
        .primoAccesso(password: _nuova.text, confermaPassword: _conferma.text);
  }

  void _esitoArrivato(StatoAccesso? prima, StatoAccesso dopo) {
    if (!(prima?.inCorso ?? false) || dopo.inCorso) return;
    // Nessuna password resta nei campi dopo un esito (DFE-43).
    _nuova.clear();
    _conferma.clear();
    if (dopo.errore != null) _focusNuova.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(servizioAccessoProvider, _esitoArrivato);
    final dati = ref.watch(primoAccessoProvider);
    if (dati == null) return const SizedBox.shrink();
    final stato = ref.watch(servizioAccessoProvider);
    final errore = stato.errore;
    final suCampi =
        haCodice(errore, 'PASSWORD_NON_VALIDA') ||
        haCodice(errore, 'PASSWORD_DIVERSE');
    return ContenitoreAccesso(
      children: [
        Text('Primo accesso', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text(
          'Utenza: ${dati.nomeUtente}. Il codice è corretto: scegliere la '
          'password. Deve avere almeno 8 caratteri, con almeno una lettera e '
          'un numero.',
        ),
        const SizedBox(height: 24),
        if (errore != null && !suCampi) ...[
          RiquadroMessaggio(testo: errore.messaggio),
          const SizedBox(height: 16),
        ],
        Form(
          key: _chiave,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CampoPassword(
                controller: _nuova,
                focusNode: _focusNuova,
                etichetta: 'Nuova password',
                autofocus: true,
                mostra: _mostraNuova,
                azione: TextInputAction.next,
                alInvio: _focusConferma.requestFocus,
                errore: haCodice(errore, 'PASSWORD_NON_VALIDA')
                    ? errore!.messaggio
                    : null,
                validatore: (valore) =>
                    (valore ?? '').isEmpty ? 'Scrivere la password.' : null,
              ),
              const SizedBox(height: 16),
              CampoPassword(
                controller: _conferma,
                focusNode: _focusConferma,
                etichetta: 'Conferma password',
                mostra: _mostraConferma,
                alInvio: _invia,
                errore: haCodice(errore, 'PASSWORD_DIVERSE')
                    ? errore!.messaggio
                    : null,
                validatore: (valore) =>
                    (valore ?? '').isEmpty ? 'Ripetere la password.' : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: stato.inCorso ? null : _invia,
          child: Text(
            stato.inCorso ? 'Salvataggio…' : 'Salva la password e accedi',
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: stato.inCorso
              ? null
              : ref.read(servizioAccessoProvider.notifier).annullaPrimoAccesso,
          child: const Text('Indietro'),
        ),
      ],
    );
  }
}
