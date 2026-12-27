/// Le tabelle delle Specifiche 5.1 … 5.7 con il nome in italiano (DFE-67).
///
/// Mancano le tabelle tecniche senza colonne di servizio (registro,
/// cancellazioni, sessioni, operazioni applicate, contatori, code dei PC).
const tabelleRegistro = <String, String>{
  'donatore': 'Donatore',
  'periodo_non_disponibilita': 'Periodo di non disponibilità',
  'motivo_non_disponibilita': 'Motivo di non disponibilità',
  'tipo_donazione': 'Tipo di donazione',
  'intervallo_donazione': 'Intervallo tra donazioni',
  'compatibilita_sangue': 'Compatibilità del sangue',
  'centro_raccolta': 'Centro di raccolta',
  'giornata_raccolta': 'Giornata di raccolta',
  'prenotazione': 'Prenotazione',
  'contatto': 'Contatto',
  'donazione': 'Donazione',
  'soglia_benemerenza': 'Soglia di benemerenza',
  'benemerenza': 'Benemerenza',
  'segnalazione': 'Segnalazione',
  'parametro': 'Parametro',
  'comune': 'Comune',
  'modello_messaggio': 'Modello di messaggio',
  'utente': 'Utenza',
  'dispositivo': 'PC',
  'uso_postazione': 'Postazione di giornata',
  'consenso': 'Consenso',
  'invio_lista': 'Invio a una lista',
  'invio_destinatario': 'Destinatario di un invio',
};

/// Le voci della tendina «Tabella», in ordine alfabetico del nome.
final List<MapEntry<String, String>> tabelleInOrdine =
    tabelleRegistro.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

/// Il nome da mostrare: una tabella sconosciuta si scrive com'è; «—» per le
/// voci senza tabella (accessi ed esportazioni).
String nomeTabella(String? tabella) =>
    tabella == null ? '—' : tabelleRegistro[tabella] ?? tabella;
