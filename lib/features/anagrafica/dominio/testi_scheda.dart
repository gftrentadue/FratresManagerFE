/// Come si scrivono i valori della scheda (DFE-80). Un valore che il client
/// non conosce si mostra com'è.
library;

import '../../../core/api/data_api.dart';
import 'scheda.dart';

String testoSesso(String sesso) => switch (sesso) {
  'M' => 'Maschio',
  'F' => 'Femmina',
  _ => sesso,
};

/// A parole: un «-» da solo si confonderebbe con un campo vuoto.
String testoFattoreRh(String fattore) => switch (fattore) {
  '+' => 'Positivo',
  '-' => 'Negativo',
  _ => fattore,
};

String testoMotivoNonAttivo(String motivo) => switch (motivo) {
  'NON_VIENE_PIU' => 'Non viene più',
  'OLTRE_70_ANNI' => 'Oltre i 70 anni',
  'NON_IDONEO_PERMANENTE' => 'Non idoneo in modo permanente',
  _ => motivo,
};

/// Uno dei controlli di `ferma_oggi` (6.5).
String testoControllo(String controllo) => switch (controllo) {
  'NASCITA_MANCANTE' => 'data di nascita mancante',
  'ETA' => 'età fuori dai limiti per donare',
  'PERIODO' => 'periodo di non disponibilità in corso',
  'INTERVALLO' => 'troppo poco tempo dall\'ultima donazione',
  'LIMITE_ANNUO' => 'limite annuo di donazioni raggiunto',
  _ => controllo,
};

/// Perché manca la prima data utile (`motivo_nessuna_data`).
String testoNessunaData(String? motivo) => switch (motivo) {
  'ETA' => 'Nessuna: oltre il limite di età',
  'NASCITA_MANCANTE' => 'Nessuna: data di nascita mancante',
  'REGOLE_INCOERENTI' =>
    'Non calcolabile: le regole di idoneità sono incoerenti. '
        'Avvisare l\'amministratore di sistema.',
  null => 'Nessuna',
  _ => 'Nessuna: $motivo',
};

String testoCategoria(String categoria) => switch (categoria) {
  'SANITARIO' => 'Sanitario',
  'PERSONALE' => 'Personale',
  _ => categoria,
};

String testoFonte(String fonte) => switch (fonte) {
  'MIGRAZIONE' => 'Archivio di Access',
  'GIORNATA' => 'Giornata di raccolta',
  'OSPEDALE' => 'Ospedale',
  'MANUALE' => 'Aggiunta a mano',
  _ => fonte,
};

/// I mezzi e i tipi della griglia dei consensi, nell'ordine in cui si mostrano
/// (DFE-85).
const canaliConsenso = ['WHATSAPP', 'EMAIL'];
const tipiConsenso = ['PRENOTAZIONE', 'GENERALI', 'DONAZIONI', 'ASSEMBLEA'];

String testoCanale(String canale) => switch (canale) {
  'WHATSAPP' => 'WhatsApp',
  'EMAIL' => 'Email',
  _ => canale,
};

String testoTipoConsenso(String tipo) => switch (tipo) {
  'PRENOTAZIONE' => 'Prenotazioni',
  'GENERALI' => 'Generali',
  'DONAZIONI' => 'Donazioni',
  'ASSEMBLEA' => 'Assemblea',
  _ => tipo,
};

String testoStatoConsenso(String stato) => switch (stato) {
  'SI' => 'Sì',
  'NO' => 'No',
  'NON_RACCOLTO' => 'Non raccolto',
  _ => stato,
};

String testoModoConsenso(String modo) => switch (modo) {
  'ACCETTAZIONE' => 'accettazione',
  'TELEFONATA' => 'telefonata',
  'MODULO' => 'modulo',
  'MIGRAZIONE' => 'migrazione',
  _ => modo,
};

/// Il tipo di un avviso (6.19). Le soglie di età sono un parametro: valgono
/// tutti gli `ETA_<n>`.
String testoSegnalazione(String tipo) {
  final eta = RegExp(r'^ETA_(\d+)$').firstMatch(tipo)?[1];
  if (eta != null) {
    final testo = 'Compiuti $eta anni';
    return eta == '48' ? '$testo: verificare l\'età fertile' : testo;
  }
  return switch (tipo) {
    'PROPOSTA_NON_ATTIVO' => 'Proposta di passaggio a non attivo',
    'PREMIO_SOTTO_SOGLIA' =>
      'Premio consegnato, ma le donazioni sono scese sotto la soglia',
    'LIMITE_SUPERATO' => 'Limite di capienza superato',
    _ => tipo,
  };
}

const _giorniDellaSettimana = [
  'lunedì',
  'martedì',
  'mercoledì',
  'giovedì',
  'venerdì',
  'sabato',
  'domenica',
];

/// I giorni preferiti: un bit per giorno, lunedì 1 … domenica 64 (5.2).
String testoGiorniPreferiti(int? maschera) {
  if (maschera == null || maschera == 127) return 'Tutti i giorni';
  if (maschera == 96) return 'Solo weekend';
  if (maschera == 112) return 'Venerdì–domenica';
  if (maschera < 1 || maschera > 127) return '$maschera';
  final giorni = [
    for (var i = 0; i < _giorniDellaSettimana.length; i++)
      if (maschera & (1 << i) != 0) _giorniDellaSettimana[i],
  ].join(', ');
  return '${giorni[0].toUpperCase()}${giorni.substring(1)}';
}

/// L'ultimo giorno dei periodi di [categoria] che coprono [oggi], o `null` se
/// non ce n'è uno. I periodi sovrapposti o contigui si concatenano, come fa il
/// Server per la prima data utile (6.5): se il primo finisce il 10 e un altro
/// copre l'11, vale la fine dell'altro.
Giorno? fineNonDisponibilita(
  Iterable<PeriodoScheda> periodi,
  String categoria,
  Giorno oggi,
) {
  final suoi = periodi.where((p) => p.categoria == categoria).toList();
  Giorno? fine;
  var giorno = oggi;
  while (true) {
    Giorno? piuLontana;
    for (final periodo in suoi) {
      if (!periodo.inCorso(giorno)) continue;
      if (piuLontana == null || periodo.dataFine.compareTo(piuLontana) > 0) {
        piuLontana = periodo.dataFine;
      }
    }
    if (piuLontana == null) return fine;
    fine = piuLontana;
    // La fine cresce a ogni giro: il ciclo si ferma.
    giorno = Giorno.daData(
      DateTime.utc(piuLontana.anno, piuLontana.mese, piuLontana.giorno + 1),
    );
  }
}
