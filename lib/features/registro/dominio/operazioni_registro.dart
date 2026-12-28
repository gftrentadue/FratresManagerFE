/// Le operazioni del registro (README del backend, «Registro») con il nome in
/// italiano (DFE-67).
const operazioniRegistro = <String, String>{
  'CREAZIONE': 'Creazione',
  'MODIFICA': 'Modifica',
  operazioneConflitto: 'Conflitto',
  'ANONIMIZZAZIONE': 'Anonimizzazione',
  // La cancellazione logica è una modifica: qui c'è solo quella fisica.
  'CANCELLAZIONE': 'Cancellazione definitiva',
  'ACCESSO': 'Accesso',
  // Vale anche per un primo accesso rifiutato.
  'ACCESSO_FALLITO': 'Accesso rifiutato',
  'PRIMO_ACCESSO': 'Primo accesso',
  'USCITA': 'Uscita',
  // La voce nasce quando lo scaricamento inizia, non quando finisce.
  'CARICA_COPIA': 'Scaricamento dell\'archivio avviato',
  'ESPORTAZIONE': 'Esportazione di dati',
  'MIGRAZIONE': 'Caricamento da Access ed Excel',
};

/// L'operazione che ha una spiegazione nel dettaglio (DFE-66).
const operazioneConflitto = 'CONFLITTO';

/// Le voci della tendina «Operazione», in ordine alfabetico del nome.
final List<MapEntry<String, String>> operazioniInOrdine =
    operazioniRegistro.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));

/// Il nome da mostrare: un'operazione sconosciuta si scrive com'è.
String nomeOperazione(String operazione) =>
    operazioniRegistro[operazione] ?? operazione;
