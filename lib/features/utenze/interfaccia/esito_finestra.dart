import '../../../core/api/servizio_scrittura.dart';

/// Il conflitto di versione su un'utenza (DFE-57).
const messaggioUtenzaModificata =
    'L\'utenza era stata modificata da un altro operatore: controlla i dati.';

/// Perché si offre di generare il codice di primo accesso (DFE-59).
enum MotivoOfferta { creata, reimpostata, riattivata }

/// L'offerta di generare il codice subito dopo la scrittura.
class OffertaCodice {
  const OffertaCodice({
    required this.idUtenza,
    required this.motivo,
    this.nomeUtente,
  });

  final String idUtenza;
  final MotivoOfferta motivo;

  /// Dopo una creazione la risposta può non averlo: la pagina lo ricava
  /// dall'elenco riletto.
  final String? nomeUtente;
}

/// Che cosa una finestra di scrittura riporta alla pagina quando si chiude.
/// `null` vuol dire «annullata»: niente da dire e niente da rileggere.
class EsitoFinestra {
  const EsitoFinestra({this.conferma, this.avviso, this.errore, this.offerta});

  /// La scrittura è riuscita: il testo da mostrare, se ce n'è uno.
  final String? conferma;

  /// Un avviso del Server: si mostra come informazione.
  final AvvisoApi? avviso;

  /// Qualcosa da controllare (conflitto di versione, utenza sparita).
  final String? errore;

  final OffertaCodice? offerta;
}
