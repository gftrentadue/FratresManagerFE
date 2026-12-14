/// Configurazione della postazione: il file `config.json`, scritto da chi
/// installa (DFE-8, DFE-21, DFE-22).
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'ambiente_postazione.dart';
import 'errore_configurazione.dart';

const nomeFileConfigurazione = 'config.json';

const _chiaveIndirizzo = 'indirizzo_api';
const _indirizzoSviluppo = 'http://127.0.0.1:8000/api/v1';
const _suffisso = '/api/v1';

/// Solo verso il PC stesso il traffico in chiaro non passa in rete (RNF-07).
const _hostLocali = {'localhost', '127.0.0.1', '::1'};

const _contenutoAtteso =
    'Deve contenere: {"$_chiaveIndirizzo": "https://server/api/v1"}';

class Configurazione {
  const Configurazione({required this.indirizzoApi});

  /// Senza la `/` finale.
  final Uri indirizzoApi;
}

/// Legge `config.json`. Se il file manca, solo nelle compilazioni di debug vale
/// l'indirizzo di sviluppo; un file presente ma sbagliato è sempre un errore.
Configurazione leggiConfigurazione(
  AmbientePostazione ambiente, {
  bool debug = kDebugMode,
}) {
  final percorso = ambiente.percorso(nomeFileConfigurazione);
  final contenuto = ambiente.leggi(nomeFileConfigurazione);

  if (contenuto == null) {
    if (debug) {
      return Configurazione(indirizzoApi: Uri.parse(_indirizzoSviluppo));
    }
    throw ErroreConfigurazione(
      'Manca il file di configurazione $percorso. $_contenutoAtteso',
    );
  }

  final Object? dati;
  try {
    dati = jsonDecode(contenuto);
  } on FormatException {
    throw ErroreConfigurazione(
      'Il file $percorso non è scritto correttamente. $_contenutoAtteso',
    );
  }

  if (dati case {_chiaveIndirizzo: final String indirizzo}) {
    return Configurazione(indirizzoApi: _controlla(indirizzo, percorso));
  }
  throw ErroreConfigurazione(
    'Nel file $percorso manca l\'indirizzo del Server. $_contenutoAtteso',
  );
}

Uri _controlla(String testo, String percorso) {
  var indirizzo = testo.trim();
  if (indirizzo.endsWith('/')) {
    indirizzo = indirizzo.substring(0, indirizzo.length - 1);
  }

  ErroreConfigurazione errore(String motivo) =>
      ErroreConfigurazione('L\'indirizzo «$testo» nel file $percorso $motivo');

  final uri = Uri.tryParse(indirizzo);
  if (uri == null ||
      !(uri.isScheme('http') || uri.isScheme('https')) ||
      uri.host.isEmpty) {
    throw errore(
      'non è valido: serve un indirizzo completo, per esempio '
      'https://server/api/v1.',
    );
  }
  if (!uri.path.endsWith(_suffisso) || uri.hasQuery || uri.hasFragment) {
    throw errore('deve finire con $_suffisso.');
  }
  if (uri.isScheme('http') && !_hostLocali.contains(uri.host)) {
    throw errore(
      'usa http://, ammesso solo verso questo computer (localhost, '
      '127.0.0.1, [::1]): per il Server serve https://.',
    );
  }
  return uri;
}
