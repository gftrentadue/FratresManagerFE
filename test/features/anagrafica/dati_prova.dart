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
