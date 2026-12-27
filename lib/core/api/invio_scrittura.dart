import 'errore_api.dart';
import 'operazione.dart';
import 'servizio_scrittura.dart';

/// Un PC che ha ancora lavoro da inviare: una voce dei `dettagli` di
/// `LAVORO_IN_SOSPESO`.
class PcInSospeso {
  const PcInSospeso({
    this.dispositivo,
    this.operazioni,
    this.silenzioso = false,
  });

  factory PcInSospeso._daVoce(Map<Object?, Object?> voce) {
    final dispositivo = voce['dispositivo'];
    final operazioni = voce['operazioni'];
    return PcInSospeso(
      dispositivo: dispositivo is String ? dispositivo : null,
      operazioni: operazioni is int ? operazioni : null,
      silenzioso: voce['silenzioso'] == true,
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

/// Il 409 `LAVORO_IN_SOSPESO`: uno o più PC di sede hanno ancora operazioni da
/// inviare (DFE-58, DFE-63). `dettagli` resta grezzo nell'errore; qui si legge
/// in modo prudente, perché il testo vero è quello del Server.
class LavoroInSospeso {
  const LavoroInSospeso([this.pc = const []]);

  /// `null` se [errore] non è un `LAVORO_IN_SOSPESO`. Le voci di forma diversa
  /// si saltano: il «Procedi comunque» resta.
  static LavoroInSospeso? daErrore(ErroreApi errore) {
    if (errore is! ErroreServer || errore.codice != 'LAVORO_IN_SOSPESO') {
      return null;
    }
    final dettagli = errore.dettagli;
    if (dettagli is! List) return const LavoroInSospeso();
    return LavoroInSospeso([
      for (final voce in dettagli)
        if (voce is Map) PcInSospeso._daVoce(voce),
    ]);
  }

  /// Per un utente possono essere più di uno.
  final List<PcInSospeso> pc;

  /// Il [PcInSospeso.riepilogo] di ogni PC, uno sotto l'altro.
  String? get riepilogo {
    final righe = [for (final uno in pc) ?uno.riepilogo];
    return righe.isEmpty ? null : righe.join('\n');
  }
}

/// Quando l'operatore chiude una finestra senza sapere se la scrittura è
/// avvenuta: l'elenco si rilegge e questo dice di controllarlo.
const messaggioEsitoIncerto =
    'Non so se l\'operazione è stata registrata: controlla l\'elenco.';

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
  InvioScrittura(
    this._nuovaOperazione, {
    required this.messaggioModificato,
    this.codiciDiConflitto = const {},
  });

  final Operazione Function() _nuovaOperazione;
  Operazione? _operazione;

  /// Che cosa dire se il Server risponde `VERSIONE_NON_VALIDA`.
  final String messaggioModificato;

  /// Altri codici che, come `NON_TROVATO`, dicono che la riga è cambiata: la
  /// finestra si chiude, si rilegge e si mostra il messaggio del Server.
  final Set<String> codiciDiConflitto;

  /// «Procedi comunque» è stato inviato con questa operazione: ogni reinvio
  /// (anche un «Riprova» dopo una rete caduta) lo ripete con la conferma, così
  /// il Server riceve sempre la stessa richiesta.
  bool _confermata = false;

  bool inCorso = false;
  ErroreApi? errore;
  LavoroInSospeso? lavoroInSospeso;

  /// Se non è `null`, qualcuno ha scritto prima di noi: la finestra si chiude e
  /// l'elenco si rilegge (`VERSIONE_NON_VALIDA`, `NON_TROVATO` e i
  /// [codiciDiConflitto]).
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
        conflitto = messaggioModificato;
      } else if (e.codice == 'NON_TROVATO' ||
          codiciDiConflitto.contains(e.codice)) {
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
