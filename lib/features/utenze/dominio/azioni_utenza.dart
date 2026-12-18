import '../../../core/api/sessione.dart';
import 'utenza.dart';

/// Un'azione sull'utenza: ammessa, oppure no con la ragione scritta (DFE-55).
/// Un'azione non ammessa non sparisce dalla schermata.
final class Azione {
  const Azione.consentita() : consentita = true, motivo = null;
  const Azione.negata(String this.motivo) : consentita = false;

  final bool consentita;

  /// Perché non si può, in italiano; `null` se l'azione è ammessa.
  final String? motivo;
}

/// Che cosa può fare l'operatore su una riga dell'elenco.
final class AzioniUtenza {
  const AzioniUtenza({
    required this.modifica,
    required this.disattiva,
    required this.reimposta,
    required this.riattiva,
    required this.generaCodice,
    required this.puoCambiareRuolo,
    this.nota,
  });

  final Azione modifica;
  final Azione disattiva;
  final Azione reimposta;
  final Azione riattiva;
  final Azione generaCodice;

  /// Nella modifica il ruolo si può scegliere (non per la propria utenza).
  final bool puoCambiareRuolo;

  /// Una frase per tutta la riga, sopra le azioni.
  final String? nota;
}

const notaRiservataAmministratore = 'Riservata all\'amministratore di sistema.';
const notaSuSeStessi =
    'Non si può fare su sé stessi: lo chiede a un altro responsabile.';
const _notaSenzaPermesso = 'Non hai il permesso di gestire le utenze.';

/// Chi può creare utenze: LIVELLO_1 e AMMINISTRATORE_SISTEMA (DFE-55).
bool puoCreareUtenze(Ruolo operatore) =>
    operatore == Ruolo.livello1 || operatore == Ruolo.amministratoreSistema;

/// I ruoli che l'operatore può assegnare: l'amministratore di sistema solo se
/// opera un amministratore di sistema (DFE-55).
List<Ruolo> ruoliAssegnabili(Ruolo operatore) => switch (operatore) {
  Ruolo.livello1 => const [Ruolo.livello1, Ruolo.livello2, Ruolo.livello3],
  Ruolo.amministratoreSistema => Ruolo.values,
  Ruolo.livello2 || Ruolo.livello3 => const [],
};

AzioniUtenza _tutteNegate(String motivo, {String? nota}) => AzioniUtenza(
  modifica: Azione.negata(motivo),
  disattiva: Azione.negata(motivo),
  reimposta: Azione.negata(motivo),
  riattiva: Azione.negata(motivo),
  generaCodice: Azione.negata(motivo),
  puoCambiareRuolo: false,
  nota: nota,
);

/// L'unico punto che decide quali azioni si offrono (DFE-55). Il Server ha
/// l'ultima parola: `PERMESSO_NEGATO` e `OPERAZIONE_SU_SE_STESSI` si mostrano
/// con il suo messaggio.
AzioniUtenza azioniConsentite({
  required Ruolo operatore,
  required String idOperatore,
  required Utenza utenza,
  required DateTime adesso,
}) {
  if (!puoCreareUtenze(operatore)) {
    return _tutteNegate(_notaSenzaPermesso, nota: _notaSenzaPermesso);
  }
  if (operatore == Ruolo.livello1 &&
      utenza.ruolo == Ruolo.amministratoreSistema) {
    return _tutteNegate(
      notaRiservataAmministratore,
      nota: notaRiservataAmministratore,
    );
  }
  if (utenza.id == idOperatore) {
    return const AzioniUtenza(
      modifica: Azione.consentita(),
      disattiva: Azione.negata(notaSuSeStessi),
      reimposta: Azione.negata(notaSuSeStessi),
      riattiva: Azione.negata(notaSuSeStessi),
      generaCodice: Azione.negata(notaSuSeStessi),
      puoCambiareRuolo: false,
      nota: notaSuSeStessi,
    );
  }

  final stato = utenza.stato(adesso);
  final disattivata = stato == StatoUtenza.disattivata;
  const gia = Azione.negata('L\'utenza è già attiva.');
  const giaDisattivata = Azione.negata('L\'utenza è disattivata.');
  return AzioniUtenza(
    modifica: const Azione.consentita(),
    disattiva: disattivata ? giaDisattivata : const Azione.consentita(),
    reimposta: disattivata
        ? const Azione.negata(
            'L\'utenza è disattivata: riattivala per farle rifare il '
            'primo accesso.',
          )
        : const Azione.consentita(),
    riattiva: disattivata ? const Azione.consentita() : gia,
    generaCodice: stato == StatoUtenza.inAttesaPrimoAccesso
        ? const Azione.consentita()
        : disattivata
        ? giaDisattivata
        : const Azione.negata(
            'Serve solo a chi deve ancora fare il primo accesso.',
          ),
    puoCambiareRuolo: true,
  );
}
