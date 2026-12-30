/// Che cosa si scrive di una scheda che c'è già (DFE-81, DFE-82): il corpo di
/// `PATCH /donatori/{id}`, con i soli campi cambiati.
///
/// Ogni sezione dà i suoi valori due volte, dalla scheda letta e da ciò che è
/// scritto nella finestra, nella stessa forma: si inviano quelli diversi. Un
/// `null` inviato svuota il campo.
///
/// Una data o un comune scritti a metà restano il testo scritto: risultano
/// cambiati, e il controllo del campo li ferma prima dell'invio.
library;

import '../../../core/interfaccia/testo_date.dart';
import 'elenchi.dart';
import 'nuovo_donatore.dart';
import 'scheda.dart';

/// Senza spazi ai lati; vuoto vale `null`.
String? testoPerApi(String? testo) {
  final pulito = (testo ?? '').trim();
  return pulito.isEmpty ? null : pulito;
}

String? codicePerApi(String? testo) =>
    testoPerApi(pulisciCodiceFiscale(testo ?? ''));

/// Una data scritta, nella forma del contratto.
String? giornoPerApi(String testo) {
  try {
    return leggiGiornoScritto(testo)?.perApi;
  } on FormatException {
    return testo;
  }
}

/// Il codice del comune scelto; senza scelta, il testo scritto.
String? comunePerApi(Comune? scelto, String testo) =>
    scelto?.codiceCatastale ?? testoPerApi(testo);

/// Nessun giorno e tutti i giorni dicono la stessa cosa: vuoto (5.2).
int? giorniPerApi(int? maschera) =>
    maschera == null || maschera == 0 || maschera == 127 ? null : maschera;

/// I campi di [dopo] diversi da quelli di [prima].
Map<String, Object?> soloCambiati(
  Map<String, Object?> prima,
  Map<String, Object?> dopo,
) => {
  for (final MapEntry(key: campo, value: valore) in dopo.entries)
    if (valore != prima[campo]) campo: valore,
};

Map<String, Object?> valoriAnagrafica(Scheda scheda) => {
  'cognome': testoPerApi(scheda.cognome),
  'nome': testoPerApi(scheda.nome),
  'sesso': scheda.sesso,
  'data_nascita': scheda.dataNascita?.perApi,
  'luogo_nascita_codice': scheda.luogoNascitaCodice,
  'codice_fiscale': codicePerApi(scheda.codiceFiscale),
};

Map<String, Object?> valoriRecapiti(Scheda scheda) => {
  'indirizzo': testoPerApi(scheda.indirizzo),
  'civico': testoPerApi(scheda.civico),
  'cap': testoPerApi(scheda.cap),
  'comune_residenza': testoPerApi(scheda.comuneResidenza),
  'telefono': testoPerApi(scheda.telefono),
  'telefono_2': testoPerApi(scheda.telefono2),
  'email': testoPerApi(scheda.email),
  'consenso_privacy_il': scheda.consensoPrivacyIl?.perApi,
};

/// «Età fertile» non c'è: si cambia solo con «Verifica età fertile», perché
/// inviarla registra una verifica (DFE-82).
Map<String, Object?> valoriSanitari(Scheda scheda) => {
  'gruppo_sanguigno': scheda.gruppoSanguigno,
  'fattore_rh': scheda.fattoreRh,
  'giorni_preferiti': giorniPerApi(scheda.giorniPreferiti),
  'preferenze_contatto': testoPerApi(scheda.preferenzeContatto),
  'note': testoPerApi(scheda.note),
};

/// «Cambia stato»: che cosa inviare per passare a [stato] con [motivo].
///
/// Verso ATTIVO il motivo lo svuota il Server. Di una scheda già non attiva si
/// può correggere il solo motivo, che non si svuota (5.2).
Map<String, Object?> campiStato(Scheda scheda, String stato, String? motivo) {
  if (stato == scheda.stato) {
    return stato == 'NON_ATTIVO' &&
            motivo != null &&
            motivo != scheda.motivoNonAttivo
        ? {'motivo_non_attivo': motivo}
        : const {};
  }
  return {
    'stato': stato,
    if (stato == 'NON_ATTIVO') 'motivo_non_attivo': motivo,
  };
}

/// Il codice fiscale di una modifica si controlla solo se cambia: un valore
/// salvato e non valido non impedisce di salvare il resto. Uno presente si
/// corregge ma non si toglie.
String? controllaCodiceModificato(String? testo, String? salvato) {
  final nuovo = codicePerApi(testo);
  if (nuovo == codicePerApi(salvato)) return null;
  if (nuovo == null) {
    return 'Il codice fiscale si può correggere ma non togliere.';
  }
  return controllaCodiceFiscale(testo);
}

/// Vero se, oltre a questa scrittura, qualcun altro ha cambiato la scheda dopo
/// la lettura.
///
/// Se non cambia niente il Server risponde con la versione che ha, e tornando
/// ATTIVO la versione può salire di più di uno (ricalcolo delle benemerenze):
/// lì non si può sapere, e la scheda si rilegge comunque.
bool schedaCambiata({
  required int versioneLetta,
  required int versioneRisposta,
  required Map<String, Object?> campi,
}) => versioneRisposta > versioneLetta + 1 && campi['stato'] != 'ATTIVO';
