import '../../../core/api/data_api.dart';
import '../../../core/api/sessione.dart';

/// In che stato è un'utenza, dedotto dai campi del Server (DFE-54).
///
/// L'ordine dei controlli è quello di [Utenza.stato]: una disattivata resta
/// «disattivata» anche se aveva un blocco.
enum StatoUtenza { disattivata, inAttesaPrimoAccesso, bloccata, attiva }

/// Un'utenza come la restituisce `GET /utenti` (Specifiche 7.8).
///
/// L'utente di sistema non compare mai nell'elenco.
final class Utenza {
  const Utenza({
    required this.id,
    required this.nome,
    required this.cognome,
    required this.nomeUtente,
    required this.ruolo,
    required this.attivo,
    required this.deveImpostarePassword,
    required this.bloccatoFino,
    required this.versione,
  });

  /// Solleva `TypeError` o `FormatException` se la forma non è quella del
  /// contratto o se il ruolo è sconosciuto: `ClientApi` lo trasforma in
  /// `ErroreRispostaNonValida`.
  factory Utenza.daJson(Object? json) {
    final dati = json! as Map<String, Object?>;
    final ruolo = Ruolo.daCodice(dati['ruolo']! as String);
    if (ruolo == null) throw const FormatException('Ruolo sconosciuto.');
    final blocco = dati['bloccato_fino_a'] as String?;
    return Utenza(
      id: dati['id']! as String,
      nome: dati['nome']! as String,
      cognome: dati['cognome']! as String,
      nomeUtente: dati['nome_utente']! as String,
      ruolo: ruolo,
      attivo: dati['attivo']! as bool,
      deveImpostarePassword: dati['deve_impostare_password']! as bool,
      bloccatoFino: blocco == null ? null : leggiDataOra(blocco),
      versione: dati['versione']! as int,
    );
  }

  /// L'elenco di `GET /utenti`.
  static List<Utenza> elencoDaJson(Object? json) => [
    for (final voce in json! as List<Object?>) Utenza.daJson(voce),
  ];

  final String id;
  final String nome;
  final String cognome;
  final String nomeUtente;
  final Ruolo ruolo;
  final bool attivo;
  final bool deveImpostarePassword;

  /// Nel fuso del PC; `null` se non è bloccata.
  final DateTime? bloccatoFino;

  /// Il contatore delle modifiche, da rimandare a ogni scrittura (DFE-25).
  final int versione;

  /// Come si ordina l'elenco del Server: cognome, poi nome.
  String get cognomeNome => '$cognome $nome';

  StatoUtenza stato(DateTime adesso) {
    if (!attivo) return StatoUtenza.disattivata;
    if (deveImpostarePassword) return StatoUtenza.inAttesaPrimoAccesso;
    final blocco = bloccatoFino;
    if (blocco != null && blocco.isAfter(adesso)) return StatoUtenza.bloccata;
    return StatoUtenza.attiva;
  }

  /// Il testo dello stato da mostrare (DFE-54).
  String descrizioneStato(DateTime adesso) => switch (stato(adesso)) {
    StatoUtenza.disattivata => 'Disattivata',
    StatoUtenza.inAttesaPrimoAccesso => 'In attesa del primo accesso',
    StatoUtenza.bloccata => 'Bloccata fino alle ${_oraEData(bloccatoFino!)}',
    StatoUtenza.attiva => 'Attiva',
  };

  /// Senza dati personali oltre al nome utente: finisce nei messaggi di prova.
  @override
  String toString() => 'Utenza($nomeUtente, ${ruolo.codice})';
}

/// «hh:mm del gg/mm/aaaa», senza le date di `intl` (nessuna inizializzazione).
String _oraEData(DateTime istante) {
  String due(int n) => n.toString().padLeft(2, '0');
  return '${due(istante.hour)}:${due(istante.minute)} del '
      '${due(istante.day)}/${due(istante.month)}/'
      '${istante.year.toString().padLeft(4, '0')}';
}

/// La lunghezza massima di nome e cognome (DFE-56).
const lunghezzaMassimaNome = 100;

/// Controllo di nome e cognome prima dell'invio (DFE-56): spazi ai lati tolti,
/// da 1 a 100 caratteri, almeno una lettera o una cifra. Il Server resta
/// l'ultima parola. Restituisce il testo dell'errore, o `null` se va bene.
String? controllaNomeUtenza(String? testo, {required String campo}) {
  final pulito = (testo ?? '').trim();
  if (pulito.isEmpty) return 'Scrivi il $campo.';
  if (pulito.runes.length > lunghezzaMassimaNome) {
    return 'Il $campo può avere al massimo $lunghezzaMassimaNome caratteri.';
  }
  if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(pulito)) {
    return 'Il $campo deve contenere almeno una lettera o una cifra.';
  }
  return null;
}
