import '../../../core/api/servizio_scrittura.dart';

/// Il conflitto di versione su un PC (DFE-63).
const messaggioPcModificato =
    'Il PC era stato modificato da un altro operatore: controlla i dati.';

/// Che cosa una finestra di scrittura riporta alla pagina quando si chiude.
/// `null` vuol dire «annullata»: niente da dire e niente da rileggere.
class EsitoPc {
  const EsitoPc({this.conferma, this.avviso, this.errore});

  /// Una scrittura riuscita, partita dalla versione [versione].
  ///
  /// Con un avviso del Server (`PC_GIA_REVOCATO`, `PC_NON_REVOCATO`) si mostra
  /// solo quello: la richiesta non ha cambiato nulla, quindi né «fatto» né
  /// «modificato da un altro operatore» direbbero il vero (DFE-63).
  factory EsitoPc.riuscita(
    RispostaScrittura risposta, {
    required int versione,
    required String conferma,
  }) => risposta.avviso != null
      ? EsitoPc(avviso: risposta.avviso)
      : EsitoPc(
          conferma: conferma,
          errore: risposta.richiedeRilettura(versione)
              ? messaggioPcModificato
              : null,
        );

  /// La scrittura è riuscita: il testo da mostrare.
  final String? conferma;

  /// Un avviso del Server: si mostra come informazione.
  final AvvisoApi? avviso;

  /// Qualcosa da controllare (conflitto, PC sparito, esito incerto).
  final String? errore;
}
