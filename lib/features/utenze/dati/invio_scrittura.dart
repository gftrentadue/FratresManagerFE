import '../../../core/api/errore_api.dart';
import '../../../core/api/operazione.dart';
import '../../../core/api/servizio_scrittura.dart';

/// Il 409 `LAVORO_IN_SOSPESO`: un PC di sede ha ancora operazioni di
/// quell'utente da inviare (DFE-58). `dettagli` resta grezzo nell'errore; qui
/// si legge in modo prudente, perché il testo vero è quello del Server.
class LavoroInSospeso {
  const LavoroInSospeso({
    this.dispositivo,
    this.operazioni,
    this.silenzioso = false,
  });

  /// `null` se [errore] non è un `LAVORO_IN_SOSPESO`.
  static LavoroInSospeso? daErrore(ErroreApi errore) {
    if (errore is! ErroreServer || errore.codice != 'LAVORO_IN_SOSPESO') {
      return null;
    }
    final dettagli = errore.dettagli;
    if (dettagli is! Map) return const LavoroInSospeso();
    final dispositivo = dettagli['dispositivo'];
    final operazioni = dettagli['operazioni'];
    return LavoroInSospeso(
      dispositivo: dispositivo is String ? dispositivo : null,
      operazioni: operazioni is int ? operazioni : null,
      silenzioso: dettagli['silenzioso'] == true,
    );
  }

  /// Il nome del PC, se il Server lo dice.
  final String? dispositivo;

  /// Quante operazioni deve ancora inviare.
  final int? operazioni;

  /// Il PC non manda battiti da più di 5 minuti: può aver lavorato senza rete
  /// (backend, `lavoro_in_sospeso.py`).
  final bool silenzioso;

  /// «PC: …, operazioni da inviare: n» e, se è silenzioso, una riga in più.
  String? get riepilogo {
    final parti = [
      if (dispositivo != null) 'PC: $dispositivo',
      if (operazioni != null) 'operazioni da inviare: $operazioni',
    ];
    final righe = [
      if (parti.isNotEmpty) parti.join(', '),
      if (silenzioso)
        'Il PC non si collega da più di 5 minuti: potrebbe avere lavoro non '
            'inviato.',
    ];
    return righe.isEmpty ? null : righe.join('\n');
  }
}

/// Quando l'operatore chiude una finestra senza sapere se la scrittura è
/// avvenuta: l'elenco si rilegge e questo dice di controllarlo.
const messaggioEsitoIncerto =
    'Non so se l\'operazione è stata registrata: controlla l\'elenco.';

const messaggioUtenzaModificata =
    'L\'utenza era stata modificata da un altro operatore: controlla i dati.';

/// La scrittura di una finestra, dal clic su «Conferma» a quando riesce o
/// l'operatore rinuncia (DFE-57, DFE-58).
///
/// Fissa l'[Operazione] al primo invio e la tiene finché l'esito è incerto
/// (rete caduta, risposta illeggibile) o il Server chiede una conferma
/// (`LAVORO_IN_SOSPESO`): il «Riprova» e «Procedi comunque» la riusano, così
/// il Server applica la scrittura una volta sola. Dopo un errore chiaro del
/// Server la scrittura non è avvenuta: l'operazione si scarta e il prossimo
/// invio ne fissa una nuova.
class InvioScrittura {
  InvioScrittura(this._nuovaOperazione);

  final Operazione Function() _nuovaOperazione;
  Operazione? _operazione;

  /// «Procedi comunque» è stato inviato con questa operazione: ogni reinvio
  /// (anche un «Riprova» dopo una rete caduta) lo ripete con la conferma, così
  /// il Server riceve sempre la stessa richiesta.
  bool _confermata = false;

  bool inCorso = false;
  ErroreApi? errore;
  LavoroInSospeso? lavoroInSospeso;

  /// Se non è `null`, qualcuno ha scritto prima di noi: la finestra si chiude e
  /// l'elenco si rilegge (`VERSIONE_NON_VALIDA`, `NON_TROVATO`).
  String? conflitto;

  /// L'operazione c'è ancora: non si sa se la scrittura sia avvenuta, o il
  /// Server aspetta una conferma. I dati inviati non si possono più cambiare.
  bool get operazioneAperta => _operazione != null;

  /// Non si sa se la scrittura sia avvenuta: serve «Riprova».
  bool get esitoIncerto =>
      errore != null && lavoroInSospeso == null && _operazione != null;

  /// Esegue [azione]; restituisce la risposta se la scrittura è riuscita,
  /// altrimenti `null` e lo stato descrive l'esito. [conferma] è
  /// `conferma_lavoro_in_sospeso`.
  Future<RispostaScrittura?> invia(
    Future<RispostaScrittura> Function(Operazione operazione, bool conferma)
    azione, {
    bool conferma = false,
  }) async {
    if (inCorso) return null;
    inCorso = true;
    errore = null;
    lavoroInSospeso = null;
    conflitto = null;
    final operazione = _operazione ??= _nuovaOperazione();
    if (conferma) _confermata = true;
    try {
      final risposta = await azione(operazione, _confermata);
      _operazione = null;
      _confermata = false;
      return risposta;
    } on ErroreServer catch (e) {
      errore = e;
      lavoroInSospeso = LavoroInSospeso.daErrore(e);
      if (e.codice == 'VERSIONE_NON_VALIDA') {
        conflitto = messaggioUtenzaModificata;
      } else if (e.codice == 'NON_TROVATO') {
        conflitto = e.messaggio;
      }
      // Dopo un errore chiaro la scrittura non è avvenuta (il Server annulla
      // la transazione): si può ripartire con un'operazione nuova. Dopo un
      // 5xx, come dopo una rete caduta, si riusa la stessa (README del
      // backend, «Rifiuti»).
      if (lavoroInSospeso == null && e.statoHttp < 500) {
        _operazione = null;
        _confermata = false;
      }
      return null;
    } on ErroreApi catch (e) {
      // Rete caduta dopo i tentativi, o risposta illeggibile: si ripete con
      // la stessa operazione.
      errore = e;
      return null;
    } finally {
      inCorso = false;
    }
  }
}
