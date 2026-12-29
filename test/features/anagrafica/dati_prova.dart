/// Risposte sintetiche della ricerca dei donatori: nessun dato di persone vere.
library;

/// L'identificativo del donatore di prova numero [n].
String idDonatore(int n) =>
    '22222222-0000-4000-8000-${n.toString().padLeft(12, '0')}';

/// Una riga di `GET /donatori?cerca=…`.
Map<String, Object?> donatoreJson({
  int matricola = 12,
  String cognome = 'Prova',
  String nome = 'Anna',
  String? dataNascita = '1980-02-05',
  String? telefono = '000 1234567',
  String stato = 'ATTIVO',
  bool segno65 = false,
  int? matricolaUnita,
}) => {
  'id': idDonatore(matricola),
  'matricola': matricola,
  'cognome': cognome,
  'nome': nome,
  'data_nascita': dataNascita,
  'telefono': telefono,
  'stato': stato,
  'segno_65_anni': segno65,
  'data_nascita_mancante': dataNascita == null,
  'matricola_unita': matricolaUnita,
};

/// La risposta intera.
Map<String, Object?> risultatiJson(
  List<Map<String, Object?>> righe, {
  bool altri = false,
}) => {'risultati': righe, 'altri': altri};

/// La risposta di `GET /donatori/{id}`: una scheda con i soli dati
/// obbligatori. Per gli altri casi si sovrascrivono le chiavi con `...`.
Map<String, Object?> schedaJson({
  int matricola = 12,
  String cognome = 'Prova',
  String nome = 'Anna',
}) => {
  'id': idDonatore(matricola),
  'matricola': matricola,
  'cognome': cognome,
  'nome': nome,
  'sesso': null,
  'data_nascita': null,
  'luogo_nascita_codice': null,
  'luogo_nascita': null,
  'luogo_nascita_testo': null,
  'codice_fiscale': null,
  'indirizzo': null,
  'civico': null,
  'cap': null,
  'comune_residenza': null,
  'telefono': null,
  'telefono_2': null,
  'telefono_da_verificare': false,
  'email': null,
  'gruppo_sanguigno': null,
  'fattore_rh': null,
  'stato': 'ATTIVO',
  'motivo_non_attivo': null,
  'stato_mostrato': 'ATTIVO',
  'benemerito': false,
  'eta_fertile': null,
  'eta_fertile_verificata_il': null,
  'eta_fertile_da_verificare': false,
  'segno_65_anni': false,
  'data_nascita_mancante': false,
  'oggi': '2027-03-12',
  'prima_data_utile': '2027-03-12',
  'motivo_nessuna_data': null,
  'idoneo_oggi': true,
  'ferma_oggi': <Object?>[],
  'giorni_preferiti': null,
  'preferenze_contatto': null,
  'consenso_privacy_il': null,
  'da_rivedere': null,
  'note': null,
  'anonimizzato_il': null,
  'modificato_il': '2026-12-01T10:00:00+01:00',
  'versione': 3,
  'periodi': <Object?>[],
  'donazioni': <Object?>[],
  'consensi': <Object?>[],
  'segnalazioni': <Object?>[],
};

/// Un periodo della scheda.
Map<String, Object?> periodoJson({
  String categoria = 'SANITARIO',
  String motivo = 'Motivo di prova',
  String dal = '2000-01-01',
  String al = '2999-12-31',
  String? note,
}) => {
  'id': '33333333-0000-4000-8000-000000000001',
  'motivo_id': '33333333-0000-4000-8000-000000000002',
  'motivo': motivo,
  'categoria': categoria,
  'automatico': false,
  'data_inizio': dal,
  'data_fine': al,
  'prenotazione_id': null,
  'note': note,
  'versione': 1,
};

/// Una donazione della scheda.
Map<String, Object?> donazioneJson({
  String data = '2026-05-10',
  String tipo = 'Sangue intero',
  String? centro = 'Sede di prova',
  String fonte = 'GIORNATA',
  bool conteggiata = true,
  String? note,
}) => {
  'id': '44444444-0000-4000-8000-000000000001',
  'data': data,
  'tipo_donazione_id': '44444444-0000-4000-8000-000000000002',
  'tipo_codice': 'SANGUE_INTERO',
  'tipo_descrizione': tipo,
  'centro_id': centro == null ? null : '44444444-0000-4000-8000-000000000003',
  'centro': centro,
  'fonte': fonte,
  'conteggiata': conteggiata,
  'prenotazione_id': null,
  'note': note,
  'versione': 1,
};

/// Un consenso registrato.
Map<String, Object?> consensoJson({
  String canale = 'WHATSAPP',
  String tipo = 'PRENOTAZIONE',
  String stato = 'SI',
  String? raccoltoIl = '2026-02-03',
  String? modo = 'MODULO',
}) => {
  'id': '55555555-0000-4000-8000-000000000001',
  'canale': canale,
  'tipo': tipo,
  'stato': stato,
  'raccolto_il': raccoltoIl,
  'modo': modo,
  'versione': 1,
};

/// Un avviso della scheda; [gestitaIl] vuoto se è da gestire.
Map<String, Object?> segnalazioneJson({
  String tipo = 'ETA_65',
  String? gestitaIl,
  String? nota,
}) => {
  'id': '66666666-0000-4000-8000-000000000001',
  'tipo': tipo,
  'riferimento': '2026-03-01',
  'prenotazione_id': null,
  'creata_il': '2026-03-01T12:00:00+01:00',
  'gestita_il': gestitaIl,
  'nota': nota,
  'versione': 1,
};
