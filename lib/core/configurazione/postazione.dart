/// Dati della postazione: il file `postazione.json`, scritto dall'app
/// (DFE-8, DFE-23, DFE-24).
library;

import 'dart:convert';

import 'package:uuid/uuid.dart';

import 'ambiente_postazione.dart';
import 'errore_configurazione.dart';

const nomeFilePostazione = 'postazione.json';

/// Gli stessi livelli ammessi da `utente.scala_testo` (RF-21).
const livelliScalaTesto = [85, 100, 115, 130, 150];
const scalaTestoPredefinita = 100;

class Postazione {
  const Postazione({
    required this.idDispositivo,
    required this.nomeComputer,
    this.scalaScelta,
  });

  /// UUID dell'installazione: è l'intestazione `X-Dispositivo`.
  final String idDispositivo;

  /// Il `nome_dispositivo` da inviare al login.
  final String nomeComputer;

  /// La scala scelta su questo PC; `null` se nessuno l'ha ancora scelta.
  final int? scalaScelta;

  int get scalaTesto => scalaScelta ?? scalaTestoPredefinita;
}

class ArchivioPostazione {
  ArchivioPostazione(this._ambiente);

  final AmbientePostazione _ambiente;

  /// Legge i dati della postazione; al primo avvio li crea.
  ///
  /// L'UUID si genera solo se il file manca. Un file danneggiato è un
  /// `ErroreConfigurazione` e resta com'è: con un UUID nuovo il Server
  /// vedrebbe un PC sconosciuto, senza il segno «sede».
  Postazione carica() {
    final contenuto = _ambiente.leggi(nomeFilePostazione);
    final nomeComputer = _ambiente.nomeComputer;

    if (contenuto == null) {
      final nuova = Postazione(
        idDispositivo: const Uuid().v4(),
        nomeComputer: nomeComputer,
      );
      _salva(nuova);
      return nuova;
    }

    final Object? dati;
    try {
      dati = jsonDecode(contenuto);
    } on FormatException {
      throw _danneggiato();
    }

    if (dati case {'id_dispositivo': final String id}
        when Uuid.isValidUUIDFormat(fromString: id)) {
      final scala = dati['scala_testo'];
      final postazione = Postazione(
        idDispositivo: id,
        nomeComputer: nomeComputer,
        scalaScelta: scala is int && livelliScalaTesto.contains(scala)
            ? scala
            : null,
      );
      if (dati['nome_computer'] != nomeComputer) _salva(postazione);
      return postazione;
    }
    throw _danneggiato();
  }

  /// Salva la scala scelta e restituisce i dati aggiornati.
  Postazione salvaScala(Postazione postazione, int scala) {
    if (!livelliScalaTesto.contains(scala)) {
      throw ArgumentError.value(scala, 'scala', 'non è un livello previsto');
    }
    final aggiornata = Postazione(
      idDispositivo: postazione.idDispositivo,
      nomeComputer: postazione.nomeComputer,
      scalaScelta: scala,
    );
    _salva(aggiornata);
    return aggiornata;
  }

  void _salva(Postazione postazione) {
    _ambiente.scrivi(
      nomeFilePostazione,
      jsonEncode({
        'id_dispositivo': postazione.idDispositivo,
        'nome_computer': postazione.nomeComputer,
        'scala_testo': ?postazione.scalaScelta,
      }),
    );
  }

  ErroreConfigurazione _danneggiato() => ErroreConfigurazione(
    'Il file ${_ambiente.percorso(nomeFilePostazione)} è danneggiato. '
    'Contiene il codice che identifica questo PC: avvisare '
    'l\'amministratore di sistema.',
  );
}
