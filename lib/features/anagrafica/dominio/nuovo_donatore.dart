/// Che cosa si scrive di un donatore nuovo (DFE-81, DFE-83, DFE-84): il corpo
/// di `POST /donatori` e i controlli che il client fa prima di inviarlo.
///
/// Il resto lo controlla il Server, di cui si mostra il messaggio.
library;

import '../../../core/api/data_api.dart';

/// Le lunghezze massime del contratto (`/api/v1/docs`).
abstract final class Lunghezze {
  static const codiceFiscale = 32;
  static const indirizzo = 200;
  static const civico = 20;
  static const cap = 10;
  static const comune = 100;
  static const telefono = 20;
  static const email = 254;
  static const preferenze = 255;
}

/// Come si invia un codice fiscale: senza spazi e in maiuscolo (DFE-83).
String pulisciCodiceFiscale(String testo) =>
    testo.replaceAll(RegExp(r'\s'), '').toUpperCase();

/// Il testo dell'errore, o `null`. Il carattere di controllo lo verifica il
/// Server (DFE-83).
String? controllaCodiceFiscale(String? testo) {
  final pulito = pulisciCodiceFiscale(testo ?? '');
  if (pulito.isEmpty) return 'Scrivi il codice fiscale.';
  if (!RegExp(r'^[A-Z0-9]{16}$').hasMatch(pulito)) {
    return 'Il codice fiscale ha 16 lettere o cifre.';
  }
  return null;
}

/// L'email è facoltativa; se c'è, ha la chiocciola.
String? controllaEmail(String? testo) {
  final pulito = (testo ?? '').trim();
  if (pulito.isEmpty || pulito.contains('@')) return null;
  return 'Nell\'email manca la chiocciola (@).';
}

/// Sotto questa età, all'inserimento, il Server mette «età fertile» a «sì»
/// (Specifiche 6.2). Il contratto non la dà: se cambia nel backend va cambiata
/// anche qui (DFE-91).
const etaLimiteFertile = 48;

/// Che cosa si sa dell'età di una donna, per «Età fertile» (DFE-91).
enum EtaDonna { sottoIlLimite, dalLimiteInSu, senzaData }

/// L'età il giorno [oggi], contata come nel Server: chi è nato il 29 febbraio,
/// negli anni non bisestili compie gli anni il 1° marzo. Una data dopo [oggi]
/// non dice niente.
EtaDonna etaDonna(Giorno? nascita, Giorno oggi) {
  if (nascita == null || nascita.compareTo(oggi) > 0) return EtaDonna.senzaData;
  final compiuti =
      oggi.mese > nascita.mese ||
      (oggi.mese == nascita.mese && oggi.giorno >= nascita.giorno);
  final anni = oggi.anno - nascita.anno - (compiuti ? 0 : 1);
  return anni < etaLimiteFertile
      ? EtaDonna.sottoIlLimite
      : EtaDonna.dalLimiteInSu;
}

/// La scelta di «Età fertile» da inviare. Sotto il limite il «sì» non parte: lo
/// mette il Server, senza registrare una verifica che nessuno ha fatto.
bool? etaFertileDaInviare(bool? scelta, EtaDonna eta) =>
    scelta == true && eta == EtaDonna.sottoIlLimite ? null : scelta;

/// Il messaggio sotto «Età fertile».
String messaggioEtaFertile(bool? scelta, EtaDonna eta) {
  if (etaFertileDaInviare(scelta, eta) != null) {
    return 'Risulterà verificata oggi';
  }
  return switch (eta) {
    EtaDonna.sottoIlLimite =>
      'Consigliato: SÌ (meno di $etaLimiteFertile anni).',
    EtaDonna.dalLimiteInSu => 'Da verificare alla prima occasione.',
    EtaDonna.senzaData =>
      'Manca la data di nascita: da verificare alla prima occasione.',
  };
}

/// Il corpo dell'inserimento: solo ciò che è stato compilato.
///
/// Un testo vuoto o di soli spazi non si invia. `eta_fertile` va solo per le
/// donne e solo se c'è una scelta da inviare ([etaFertileDaInviare]): senza,
/// vale la regola del Server. I giorni preferiti non si inviano se non è scelto
/// nessun giorno o lo sono tutti (vuoto = tutti, Specifiche 5.2).
Map<String, Object?> corpoNuovoDonatore({
  required String cognome,
  required String nome,
  required String codiceFiscale,
  String? sesso,
  Giorno? dataNascita,
  String? luogoNascitaCodice,
  String indirizzo = '',
  String civico = '',
  String cap = '',
  String comuneResidenza = '',
  String telefono = '',
  String telefono2 = '',
  String email = '',
  Giorno? consensoPrivacyIl,
  String? gruppoSanguigno,
  String? fattoreRh,
  bool? etaFertile,
  int giorniPreferiti = 0,
  String preferenzeContatto = '',
  String note = '',
}) {
  String? scritto(String testo) {
    final pulito = testo.trim();
    return pulito.isEmpty ? null : pulito;
  }

  return {
    'cognome': cognome.trim(),
    'nome': nome.trim(),
    'codice_fiscale': pulisciCodiceFiscale(codiceFiscale),
    'sesso': ?sesso,
    'data_nascita': ?dataNascita?.perApi,
    'luogo_nascita_codice': ?luogoNascitaCodice,
    'indirizzo': ?scritto(indirizzo),
    'civico': ?scritto(civico),
    'cap': ?scritto(cap),
    'comune_residenza': ?scritto(comuneResidenza),
    'telefono': ?scritto(telefono),
    'telefono_2': ?scritto(telefono2),
    'email': ?scritto(email),
    'consenso_privacy_il': ?consensoPrivacyIl?.perApi,
    'gruppo_sanguigno': ?gruppoSanguigno,
    'fattore_rh': ?fattoreRh,
    'eta_fertile': ?(sesso == 'F' ? etaFertile : null),
    'giorni_preferiti': ?(giorniPreferiti == 0 || giorniPreferiti == 127
        ? null
        : giorniPreferiti),
    'preferenze_contatto': ?scritto(preferenzeContatto),
    'note': ?scritto(note),
  };
}
