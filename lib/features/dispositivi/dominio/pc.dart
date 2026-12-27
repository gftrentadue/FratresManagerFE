import '../../../core/api/data_api.dart';
import '../../../core/interfaccia/azione.dart';
import '../../../core/interfaccia/testo_date.dart';

/// Un PC come lo restituisce `GET /dispositivi` (Specifiche 7.5): si annota da
/// sé al primo accesso, e solo l'amministratore di sistema lo gestisce.
final class Pc {
  const Pc({
    required this.id,
    required this.nome,
    required this.sede,
    required this.annotatoDa,
    required this.annotatoIl,
    required this.ultimoUso,
    required this.revocatoIl,
    required this.versione,
  });

  /// Solleva `TypeError` o `FormatException` se la forma non è quella del
  /// contratto: `ClientApi` lo trasforma in `ErroreRispostaNonValida`.
  factory Pc.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final chi = dati['registrato_da'] as Map<String, Object?>?;
    final usato = dati['ultimo_uso_il'] as String?;
    final revocato = dati['revocato_il'] as String?;
    return Pc(
      id: dati['id']! as String,
      nome: dati['nome']! as String,
      sede: dati['sede']! as bool,
      annotatoDa: chi == null
          ? null
          : '${chi['cognome']! as String} ${chi['nome']! as String} '
                '(${chi['nome_utente']! as String})',
      annotatoIl: leggiDataOra(dati['registrato_il']! as String),
      ultimoUso: usato == null ? null : leggiDataOra(usato),
      revocatoIl: revocato == null ? null : leggiDataOra(revocato),
      versione: dati['versione']! as int,
    );
  }

  /// L'elenco di `GET /dispositivi`.
  static List<Pc> elencoDaJson(Object? json) => [
    for (final voce in json! as List<Object?>) Pc.daJson(voce),
  ];

  /// È l'UUID che quel PC manda in `X-Dispositivo`.
  final String id;
  final String nome;
  final bool sede;

  /// «Cognome Nome (nome utente)» di chi ha fatto il primo accesso da qui.
  final String? annotatoDa;
  final DateTime annotatoIl;

  /// `null` se non ha mai avuto una sessione.
  final DateTime? ultimoUso;
  final DateTime? revocatoIl;

  /// Il contatore delle modifiche, da rimandare a ogni scrittura (DFE-25).
  final int versione;

  bool get revocato => revocatoIl != null;

  /// È il PC con l'identificativo dato (quello in uso).
  bool eIlPc(String idDispositivo) =>
      id.toLowerCase() == idDispositivo.toLowerCase();

  String get descrizioneSede => sede ? 'Sì' : 'No';

  String get descrizioneStato => switch (revocatoIl) {
    null => 'Attivo',
    final quando => 'Revocato il ${testoData(quando)}',
  };

  String get descrizioneUltimoUso => switch (ultimoUso) {
    null => 'Mai',
    final quando => testoDataOra(quando),
  };
}

/// Le azioni che possono non essere ammesse (DFE-62). «Rinomina» lo è sempre,
/// «Riammetti» si offre solo per un PC revocato.
final class AzioniPc {
  const AzioniPc({required this.cambiaSede, required this.revoca});

  final Azione cambiaSede;
  final Azione revoca;
}

const notaPcRevocato = 'Il PC è revocato: prima va riammesso.';
const notaPcInUso = 'Il PC che si sta usando va revocato da un altro PC.';

/// Il Server ha l'ultima parola: `PC_REVOCATO` e `OPERAZIONE_SU_PC_IN_USO` si
/// mostrano con il suo messaggio.
AzioniPc azioniPc(Pc pc, {required bool inUso}) => AzioniPc(
  cambiaSede: pc.revocato
      ? const Azione.negata(notaPcRevocato)
      : const Azione.consentita(),
  revoca: inUso ? const Azione.negata(notaPcInUso) : const Azione.consentita(),
);

/// La lunghezza massima del nome di un PC (backend).
const lunghezzaMassimaNomePc = 100;

/// Controllo del nome prima dell'invio: spazi ai lati tolti, da 1 a 100
/// caratteri. Restituisce il testo dell'errore, o `null` se va bene.
String? controllaNomePc(String? testo) {
  final pulito = (testo ?? '').trim();
  if (pulito.isEmpty) return 'Scrivi il nome del PC.';
  if (pulito.runes.length > lunghezzaMassimaNomePc) {
    return 'Il nome può avere al massimo $lunghezzaMassimaNomePc caratteri.';
  }
  return null;
}
