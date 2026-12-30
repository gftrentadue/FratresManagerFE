/// Con che cosa si chiude una finestra che scrive sulla scheda, e i testi che
/// ne seguono (DFE-81, DFE-82).
library;

import '../../../core/api/servizio_scrittura.dart';
import '../dominio/modifica_donatore.dart';
import '../dominio/scheda.dart';

const messaggioSchedaCambiata =
    'La scheda era cambiata dall\'ultima lettura: controlla i dati.';

const messaggioSchedaModificata =
    'La scheda era stata modificata da un altro operatore: controlla i dati.';

const messaggioModificaIncerta =
    'Non so se la modifica è stata registrata: controlla la scheda.';

/// I rifiuti che dicono che la scheda non è più quella sullo schermo: la
/// finestra si chiude e la scheda si rilegge.
const codiciSchedaCambiata = {
  'DONATORE_NON_TROVATO',
  'SCHEDA_UNITA',
  'SCHEDA_ANONIMIZZATA',
};

/// Che cosa la pagina della scheda mostra dopo una finestra. Di norma la scheda
/// si rilegge; con [apriScheda] si va invece su un'altra.
class EsitoScheda {
  const EsitoScheda({
    this.conferma,
    this.errore,
    this.informazioni = const [],
    this.apriScheda,
  });

  /// Una scrittura riuscita: [fatto], l'avviso del Server e, se serve, che la
  /// scheda era cambiata.
  factory EsitoScheda.riuscita(
    RispostaScrittura risposta, {
    required Scheda letta,
    required Map<String, Object?> campi,
    required String fatto,
  }) => EsitoScheda(
    conferma: fatto,
    informazioni: [
      ?risposta.avviso?.messaggio,
      if (schedaCambiata(
        versioneLetta: letta.versione,
        versioneRisposta: risposta.versione,
        campi: campi,
      ))
        messaggioSchedaCambiata,
    ],
  );

  final String? conferma;
  final String? errore;
  final List<String> informazioni;

  /// La scheda che ha già il codice fiscale scritto (DFE-83).
  final String? apriScheda;

  /// Vero se c'è qualcosa che l'operatore deve leggere.
  bool get daLeggere => errore != null || informazioni.isNotEmpty;
}
